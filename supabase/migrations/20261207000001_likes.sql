-- Phase 4 (extra, requested by the user): likes ("tim") on photos.
-- Run once in Supabase Dashboard -> SQL Editor (safe to re-run).
--
-- ANONYMITY: likes have NO table privileges for API roles. The app only
-- ever gets a like COUNT and whether the CALLER liked it. Nobody can list
-- who liked a photo, so an anonymous author liking their own photo
-- reveals nothing. No Realtime on likes.

create table if not exists public.likes (
  post_id uuid not null references public.posts (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);
create index if not exists likes_user_idx on public.likes (user_id);

alter table public.likes enable row level security;
revoke all on public.likes from anon, authenticated;

-- ---------------------------------------------------------------------------
-- get_like_state: count + liked_by_me for up to 100 posts at once.
-- Likes from banned accounts are not counted.
-- ---------------------------------------------------------------------------
create or replace function public.get_like_state(p_post_ids uuid[])
returns table (post_id uuid, like_count int, liked_by_me boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select ids.id,
         (select count(*)::int from public.likes l
            join public.profiles pr on pr.id = l.user_id
           where l.post_id = ids.id and not pr.is_banned),
         exists (select 1 from public.likes l
                  where l.post_id = ids.id and l.user_id = auth.uid())
  from (select distinct unnest(p_post_ids[1:100]) as id) ids
  where auth.uid() is not null
    and public._post_visible(ids.id);
$$;

-- ---------------------------------------------------------------------------
-- set_like: like (true) or unlike (false). Returns the new state.
-- ---------------------------------------------------------------------------
create or replace function public.set_like(p_post_id uuid, p_liked boolean)
returns table (like_count int, liked_by_me boolean)
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public._require_active_user();
begin
  if not public._post_visible(p_post_id) then
    raise exception 'post_not_found' using errcode = 'P0002';
  end if;
  if coalesce(p_liked, false) then
    insert into public.likes (post_id, user_id) values (p_post_id, v_uid)
    on conflict do nothing;
  else
    delete from public.likes where post_id = p_post_id and user_id = v_uid;
  end if;
  return query
    select s.like_count, s.liked_by_me
    from public.get_like_state(array[p_post_id]) s;
end;
$$;

revoke all on function public.get_like_state(uuid[]) from public, anon;
revoke all on function public.set_like(uuid, boolean) from public, anon;
grant execute on function public.get_like_state(uuid[]) to authenticated;
grant execute on function public.set_like(uuid, boolean) to authenticated;
