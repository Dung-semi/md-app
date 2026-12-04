-- Phase 7: in-app notifications (bell) + device tokens for push (FCM).
-- Run once in Supabase Dashboard -> SQL Editor (safe to re-run).
--
-- ANONYMITY (SPEC 9.6): a notification about a post (comment) is created
-- ONLY for the post owner, by a trigger. Nobody else ever gets a row that
-- points at an anonymous post. The bell RPC shows the commenter's name
-- (comments are always named) and the place label only to the owner.
--
-- notifications / device_tokens: no table privileges for API roles. Reads
-- and writes go through SECURITY DEFINER functions scoped to auth.uid().
-- The `push` Edge Function reads them with the secret key (server only).

-- ---------------------------------------------------------------------------
-- tables
-- ---------------------------------------------------------------------------
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  type text not null
    constraint notifications_type check (type in ('comment', 'friend_request', 'friend_accepted')),
  -- comment: post id; friend_*: the other user's id
  ref_id uuid not null,
  actor_id uuid references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  read_at timestamptz
);
create index if not exists notifications_user_time_idx on public.notifications (user_id, created_at desc);
create index if not exists notifications_unread_idx on public.notifications (user_id) where read_at is null;

alter table public.notifications enable row level security;
revoke all on public.notifications from anon, authenticated;

create table if not exists public.device_tokens (
  token text primary key
    constraint device_tokens_len check (char_length(token) between 20 and 4096),
  user_id uuid not null references public.profiles (id) on delete cascade,
  updated_at timestamptz not null default now()
);
create index if not exists device_tokens_user_idx on public.device_tokens (user_id);

alter table public.device_tokens enable row level security;
revoke all on public.device_tokens from anon, authenticated;

-- ---------------------------------------------------------------------------
-- triggers that create notifications
-- ---------------------------------------------------------------------------
-- New comment -> the post owner (never the commenter themself, never anyone else).
create or replace function public._notify_on_comment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner uuid;
begin
  select p.user_id into v_owner from public.posts p where p.id = new.post_id;
  if v_owner is not null and v_owner <> new.user_id then
    insert into public.notifications (user_id, type, ref_id, actor_id)
    values (v_owner, 'comment', new.post_id, new.user_id);
  end if;
  return null;
end;
$$;
revoke all on function public._notify_on_comment() from public, anon, authenticated;

drop trigger if exists comments_notify on public.comments;
create trigger comments_notify
  after insert on public.comments
  for each row execute function public._notify_on_comment();

-- Friend request sent -> addressee. Request accepted -> requester.
create or replace function public._notify_on_friendship()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' and new.status = 'pending' then
    insert into public.notifications (user_id, type, ref_id, actor_id)
    values (new.addressee_id, 'friend_request', new.requester_id, new.requester_id);
  elsif tg_op = 'UPDATE' and old.status = 'pending' and new.status = 'accepted' then
    insert into public.notifications (user_id, type, ref_id, actor_id)
    values (new.requester_id, 'friend_accepted', new.addressee_id, new.addressee_id);
  end if;
  return null;
end;
$$;
revoke all on function public._notify_on_friendship() from public, anon, authenticated;

drop trigger if exists friendships_notify on public.friendships;
create trigger friendships_notify
  after insert or update of status on public.friendships
  for each row execute function public._notify_on_friendship();

-- ---------------------------------------------------------------------------
-- bell RPCs
-- ---------------------------------------------------------------------------
create or replace function public.get_notifications(
  p_before timestamptz default null,
  p_max int default 30
)
returns table (
  id uuid,
  type text,
  ref_id uuid,
  actor_id uuid,
  actor_username text,
  actor_display_name text,
  place_label text,
  created_at timestamptz,
  read_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select n.id, n.type, n.ref_id, n.actor_id, a.username, a.display_name,
         case when n.type = 'comment' then po.place_label end,
         n.created_at, n.read_at
  from public.notifications n
  left join public.profiles a on a.id = n.actor_id
  left join public.posts po on n.type = 'comment' and po.id = n.ref_id
  where n.user_id = public._require_active_user()
    and (p_before is null or n.created_at < p_before)
  order by n.created_at desc
  limit least(greatest(coalesce(p_max, 30), 1), 100);
$$;

create or replace function public.unread_notification_count()
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::int from public.notifications
  where user_id = public._require_active_user() and read_at is null;
$$;

-- Marks all my notifications read. Returns how many changed.
create or replace function public.mark_notifications_read()
returns int
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public._require_active_user();
  v_n int;
begin
  update public.notifications set read_at = now()
   where user_id = v_uid and read_at is null;
  get diagnostics v_n = row_count;
  return v_n;
end;
$$;

-- ---------------------------------------------------------------------------
-- device tokens (one token belongs to whoever registered it last)
-- ---------------------------------------------------------------------------
create or replace function public.register_device_token(p_token text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  insert into public.device_tokens (token, user_id, updated_at)
  values (p_token, v_uid, now())
  on conflict (token) do update set user_id = excluded.user_id, updated_at = now();
  -- Keep at most 5 devices per user.
  delete from public.device_tokens d
   where d.user_id = v_uid
     and d.token not in (
       select t.token from public.device_tokens t
       where t.user_id = v_uid order by t.updated_at desc limit 5
     );
end;
$$;

create or replace function public.remove_device_token(p_token text)
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  delete from public.device_tokens
  where token = p_token and user_id = auth.uid();
$$;

revoke all on function public.get_notifications(timestamptz, int) from public, anon;
revoke all on function public.unread_notification_count() from public, anon;
revoke all on function public.mark_notifications_read() from public, anon;
revoke all on function public.register_device_token(text) from public, anon;
revoke all on function public.remove_device_token(text) from public, anon;
grant execute on function public.get_notifications(timestamptz, int) to authenticated;
grant execute on function public.unread_notification_count() to authenticated;
grant execute on function public.mark_notifications_read() to authenticated;
grant execute on function public.register_device_token(text) to authenticated;
grant execute on function public.remove_device_token(text) to authenticated;

-- The `push` Edge Function connects with a secret key (role service_role).
-- New tables get no automatic grants in this project, so grant exactly what
-- it reads/deletes. service_role is server-only and bypasses RLS.
grant select, delete on public.device_tokens to service_role;
grant select (id, username, display_name) on public.profiles to service_role;
grant select (id, place_label) on public.posts to service_role;
