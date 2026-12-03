-- Phase 5: friendships, user search, friend profiles, "Bạn bè" map filter.
-- Run once in Supabase Dashboard -> SQL Editor (safe to re-run).
--
-- ANONYMITY (SPEC 7.4, 7.5, 9.7):
--   * get_user_posts and the friends map filter return ONLY non-anonymous
--     posts of accepted friends.
--   * friendships has no table privileges for API roles; all access goes
--     through SECURITY DEFINER functions that only touch the caller's rows.

create table if not exists public.friendships (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.profiles (id) on delete cascade,
  addressee_id uuid not null references public.profiles (id) on delete cascade,
  status text not null default 'pending'
    constraint friendships_status check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  responded_at timestamptz,
  constraint friendships_not_self check (requester_id <> addressee_id)
);
-- One row per pair, whichever direction.
create unique index if not exists friendships_pair_uidx on public.friendships
  (least(requester_id, addressee_id), greatest(requester_id, addressee_id));
create index if not exists friendships_addressee_idx on public.friendships (addressee_id, status);
create index if not exists friendships_requester_idx on public.friendships (requester_id, status);

alter table public.friendships enable row level security;
revoke all on public.friendships from anon, authenticated;

-- ---------------------------------------------------------------------------
-- helpers
-- ---------------------------------------------------------------------------
create or replace function public._are_friends(p_a uuid, p_b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.friendships f
    where f.status = 'accepted'
      and least(f.requester_id, f.addressee_id) = least(p_a, p_b)
      and greatest(f.requester_id, f.addressee_id) = greatest(p_a, p_b)
  );
$$;
revoke all on function public._are_friends(uuid, uuid) from public, anon, authenticated;

-- Relation of the caller to another user:
-- 'self' | 'friends' | 'outgoing' (I asked) | 'incoming' (they asked) | 'none'
create or replace function public._relation(p_other uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when p_other = auth.uid() then 'self'
    else coalesce((
      select case
        when f.status = 'accepted' then 'friends'
        when f.requester_id = auth.uid() then 'outgoing'
        else 'incoming'
      end
      from public.friendships f
      where least(f.requester_id, f.addressee_id) = least(p_other, auth.uid())
        and greatest(f.requester_id, f.addressee_id) = greatest(p_other, auth.uid())
    ), 'none')
  end;
$$;
revoke all on function public._relation(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- search_users: username prefix, max 20, not banned, not me.
-- ---------------------------------------------------------------------------
create or replace function public.search_users(p_q text)
returns table (id uuid, username text, display_name text, relation text)
language sql
stable
security definer
set search_path = ''
as $$
  with q as (select lower(trim(coalesce(p_q, ''))) as s)
  select pr.id, pr.username, pr.display_name, public._relation(pr.id)
  from public.profiles pr, q
  where auth.uid() is not null
    and char_length(q.s) between 1 and 20
    and q.s ~ '^[a-z0-9_]+$'
    and pr.username like q.s || '%'
    and pr.id <> auth.uid()
    and not pr.is_banned
  order by pr.username = q.s desc, char_length(pr.username), pr.username
  limit 20;
$$;

-- ---------------------------------------------------------------------------
-- get_profile: public info + relation. Nothing else for non-friends.
-- ---------------------------------------------------------------------------
create or replace function public.get_profile(p_user_id uuid)
returns table (id uuid, username text, display_name text, relation text)
language sql
stable
security definer
set search_path = ''
as $$
  select pr.id, pr.username, pr.display_name, public._relation(pr.id)
  from public.profiles pr
  where pr.id = p_user_id
    and auth.uid() is not null
    and (not pr.is_banned or pr.id = auth.uid());
$$;

-- ---------------------------------------------------------------------------
-- send_friend_request: if they already asked me, this accepts.
-- Returns the new relation.
-- ---------------------------------------------------------------------------
create or replace function public.send_friend_request(p_user_id uuid)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public._require_active_user();
  v_rel text;
begin
  if p_user_id = v_uid then
    raise exception 'cannot_friend_self' using errcode = '22023';
  end if;
  if not exists (select 1 from public.profiles where id = p_user_id and not is_banned) then
    raise exception 'user_not_found' using errcode = 'P0002';
  end if;
  v_rel := public._relation(p_user_id);
  if v_rel = 'incoming' then
    update public.friendships
       set status = 'accepted', responded_at = now()
     where requester_id = p_user_id and addressee_id = v_uid and status = 'pending';
    return 'friends';
  end if;
  if v_rel in ('friends', 'outgoing') then
    return v_rel;
  end if;
  if (select count(*) from public.friendships
      where requester_id = v_uid and created_at > now() - interval '24 hours') >= 50 then
    raise exception 'daily_friend_limit' using errcode = '54000';
  end if;
  insert into public.friendships (requester_id, addressee_id)
  values (v_uid, p_user_id)
  on conflict do nothing;
  return public._relation(p_user_id);
end;
$$;

-- ---------------------------------------------------------------------------
-- respond_friend_request: accept or decline a request someone sent me.
-- ---------------------------------------------------------------------------
create or replace function public.respond_friend_request(p_user_id uuid, p_accept boolean)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public._require_active_user();
begin
  if coalesce(p_accept, false) then
    update public.friendships
       set status = 'accepted', responded_at = now()
     where requester_id = p_user_id and addressee_id = v_uid and status = 'pending';
  else
    delete from public.friendships
     where requester_id = p_user_id and addressee_id = v_uid and status = 'pending';
  end if;
  if not found then
    raise exception 'request_not_found' using errcode = 'P0002';
  end if;
  return public._relation(p_user_id);
end;
$$;

-- ---------------------------------------------------------------------------
-- remove_friend: unfriend, or cancel my outgoing request. Either side.
-- ---------------------------------------------------------------------------
create or replace function public.remove_friend(p_user_id uuid)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  delete from public.friendships f
   where least(f.requester_id, f.addressee_id) = least(p_user_id, auth.uid())
     and greatest(f.requester_id, f.addressee_id) = greatest(p_user_id, auth.uid())
     and (f.status = 'accepted' or f.requester_id = auth.uid());
  return public._relation(p_user_id);
end;
$$;

-- ---------------------------------------------------------------------------
-- get_friends / get_friend_requests
-- ---------------------------------------------------------------------------
create or replace function public.get_friends()
returns table (id uuid, username text, display_name text, since timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select pr.id, pr.username, pr.display_name, coalesce(f.responded_at, f.created_at)
  from public.friendships f
  join public.profiles pr
    on pr.id = case when f.requester_id = auth.uid() then f.addressee_id else f.requester_id end
  where f.status = 'accepted'
    and auth.uid() in (f.requester_id, f.addressee_id)
    and not pr.is_banned
  order by lower(coalesce(nullif(pr.display_name, ''), pr.username));
$$;

-- direction: 'incoming' (to me, needs an answer) or 'outgoing' (I sent).
create or replace function public.get_friend_requests()
returns table (id uuid, username text, display_name text, direction text, created_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select pr.id, pr.username, pr.display_name,
         case when f.addressee_id = auth.uid() then 'incoming' else 'outgoing' end,
         f.created_at
  from public.friendships f
  join public.profiles pr
    on pr.id = case when f.requester_id = auth.uid() then f.addressee_id else f.requester_id end
  where f.status = 'pending'
    and auth.uid() in (f.requester_id, f.addressee_id)
    and not pr.is_banned
  order by f.created_at desc;
$$;

-- ---------------------------------------------------------------------------
-- get_user_posts: a FRIEND's non-anonymous posts (map + grid, SPEC 6.9).
-- Returns nothing unless the caller is an accepted friend.
-- ---------------------------------------------------------------------------
create or replace function public.get_user_posts(
  p_user_id uuid,
  p_before timestamptz default null,
  p_max_count int default 200
)
returns table (
  id uuid,
  thumb_path text,
  place_label text,
  lat double precision,
  lng double precision,
  taken_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.thumb_path, p.place_label,
         extensions.st_y(p.location::extensions.geometry),
         extensions.st_x(p.location::extensions.geometry),
         p.taken_at
  from public.posts p
  join public.profiles pr on pr.id = p.user_id
  where p.user_id = p_user_id
    and auth.uid() is not null
    and public._are_friends(auth.uid(), p_user_id)
    and not p.is_anonymous
    and not p.is_hidden
    and not pr.is_banned
    and (p_before is null or p.taken_at < p_before)
  order by p.taken_at desc
  limit least(greatest(coalesce(p_max_count, 200), 1), 500);
$$;

-- ---------------------------------------------------------------------------
-- get_posts_in_bbox: now with a working "Bạn bè" filter
-- (non-anonymous posts of accepted friends only).
-- ---------------------------------------------------------------------------
create or replace function public.get_posts_in_bbox(
  p_min_lat double precision,
  p_min_lng double precision,
  p_max_lat double precision,
  p_max_lng double precision,
  p_friends_only boolean default false,
  p_max_count int default 300
)
returns table (
  id uuid,
  thumb_path text,
  lat double precision,
  lng double precision,
  taken_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.thumb_path,
         extensions.st_y(p.location::extensions.geometry),
         extensions.st_x(p.location::extensions.geometry),
         p.taken_at
  from public.posts p
  join public.profiles pr on pr.id = p.user_id
  where auth.uid() is not null
    and not p.is_hidden
    and not pr.is_banned
    and (not coalesce(p_friends_only, false)
         or (not p.is_anonymous
             and p.user_id <> auth.uid()
             and public._are_friends(auth.uid(), p.user_id)))
    and p.location operator(extensions.&&) extensions.st_makeenvelope(
          greatest(p_min_lng, -180), greatest(p_min_lat, -90),
          least(p_max_lng, 180), least(p_max_lat, 90), 4326)::extensions.geography
  order by p.taken_at desc
  limit least(greatest(coalesce(p_max_count, 300), 1), 300);
$$;

revoke all on function public.search_users(text) from public, anon;
revoke all on function public.get_profile(uuid) from public, anon;
revoke all on function public.send_friend_request(uuid) from public, anon;
revoke all on function public.respond_friend_request(uuid, boolean) from public, anon;
revoke all on function public.remove_friend(uuid) from public, anon;
revoke all on function public.get_friends() from public, anon;
revoke all on function public.get_friend_requests() from public, anon;
revoke all on function public.get_user_posts(uuid, timestamptz, int) from public, anon;
grant execute on function public.search_users(text) to authenticated;
grant execute on function public.get_profile(uuid) to authenticated;
grant execute on function public.send_friend_request(uuid) to authenticated;
grant execute on function public.respond_friend_request(uuid, boolean) to authenticated;
grant execute on function public.remove_friend(uuid) to authenticated;
grant execute on function public.get_friends() to authenticated;
grant execute on function public.get_friend_requests() to authenticated;
grant execute on function public.get_user_posts(uuid, timestamptz, int) to authenticated;
