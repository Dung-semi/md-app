-- Phase 6: direct messages between friends (text only), unread counts,
-- Realtime on `messages` only.
-- Run once in Supabase Dashboard -> SQL Editor (safe to re-run).
--
-- SECURITY (SPEC 8.2, 8.4, 9):
--   * authenticated may SELECT only rows where they are sender or recipient
--     (RLS). This is needed so Realtime can deliver new rows to the
--     recipient; Realtime applies the same RLS policy.
--   * No INSERT/UPDATE/DELETE privileges: sending and marking read go
--     through SECURITY DEFINER functions that check friendship.
--   * Realtime is enabled for `messages` ONLY (never posts/comments).
--   * Messages carry no post data, so they cannot reveal anonymous authors.

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.profiles (id) on delete cascade,
  recipient_id uuid not null references public.profiles (id) on delete cascade,
  body text not null
    constraint messages_body_len check (char_length(body) between 1 and 1000),
  created_at timestamptz not null default now(),
  read_at timestamptz,
  constraint messages_not_self check (sender_id <> recipient_id)
);
create index if not exists messages_pair_time_idx on public.messages
  (least(sender_id, recipient_id), greatest(sender_id, recipient_id), created_at desc);
create index if not exists messages_unread_idx on public.messages (recipient_id, sender_id)
  where read_at is null;
create index if not exists messages_sender_time_idx on public.messages (sender_id, created_at desc);

alter table public.messages enable row level security;
revoke all on public.messages from anon, authenticated;
grant select on public.messages to authenticated;

drop policy if exists messages_select_own on public.messages;
create policy messages_select_own on public.messages
  for select to authenticated
  using ((select auth.uid()) in (sender_id, recipient_id));

-- Realtime: messages only.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'messages'
  ) then
    alter publication supabase_realtime add table public.messages;
  end if;
end
$$;

-- ---------------------------------------------------------------------------
-- send_message: only to accepted friends. 1000 messages / 24h.
-- ---------------------------------------------------------------------------
create or replace function public.send_message(p_to uuid, p_body text)
returns table (id uuid, created_at timestamptz)
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public._require_active_user();
  v_body text := btrim(coalesce(p_body, ''));
begin
  if p_to = v_uid then
    raise exception 'cannot_message_self' using errcode = '22023';
  end if;
  if char_length(v_body) not between 1 and 1000 then
    raise exception 'invalid_message' using errcode = '22023';
  end if;
  if not public._are_friends(v_uid, p_to) then
    raise exception 'not_friends' using errcode = '42501';
  end if;
  if (select count(*) from public.messages m
      where m.sender_id = v_uid and m.created_at > now() - interval '24 hours') >= 1000 then
    raise exception 'daily_message_limit' using errcode = '54000';
  end if;
  return query
    insert into public.messages as m (sender_id, recipient_id, body)
    values (v_uid, p_to, v_body)
    returning m.id, m.created_at;
end;
$$;

-- ---------------------------------------------------------------------------
-- get_conversations: every friend (even with no messages yet) plus anyone
-- I have old messages with. Newest conversation first.
-- ---------------------------------------------------------------------------
create or replace function public.get_conversations()
returns table (
  user_id uuid,
  username text,
  display_name text,
  last_body text,
  last_at timestamptz,
  last_from_me boolean,
  unread_count int,
  is_friend boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  with me as (select public._require_active_user() as id),
  mine as (
    select case when m.sender_id = me.id then m.recipient_id else m.sender_id end as other_id,
           m.body, m.created_at, m.sender_id = me.id as from_me
    from public.messages m, me
    where me.id in (m.sender_id, m.recipient_id)
  ),
  last_msg as (
    select distinct on (other_id) other_id, body, created_at, from_me
    from mine
    order by other_id, created_at desc
  ),
  friend_ids as (
    select case when f.requester_id = me.id then f.addressee_id else f.requester_id end as other_id
    from public.friendships f, me
    where f.status = 'accepted' and me.id in (f.requester_id, f.addressee_id)
  ),
  unread as (
    select m.sender_id as other_id, count(*)::int as n
    from public.messages m, me
    where m.recipient_id = me.id and m.read_at is null
    group by m.sender_id
  ),
  ids as (
    select other_id from last_msg
    union
    select other_id from friend_ids
  )
  select p.id, p.username, p.display_name,
         l.body, l.created_at, coalesce(l.from_me, false),
         coalesce(u.n, 0),
         exists (select 1 from friend_ids fi where fi.other_id = p.id)
  from ids
  join public.profiles p on p.id = ids.other_id
  left join last_msg l on l.other_id = ids.other_id
  left join unread u on u.other_id = ids.other_id
  order by l.created_at desc nulls last, p.username;
$$;

-- ---------------------------------------------------------------------------
-- get_messages: one conversation, newest first, 30 per page.
-- Works after unfriending too (old messages stay readable).
-- ---------------------------------------------------------------------------
create or replace function public.get_messages(
  p_other uuid,
  p_before timestamptz default null,
  p_max int default 30
)
returns table (
  id uuid,
  from_me boolean,
  body text,
  created_at timestamptz,
  read_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  with me as (select public._require_active_user() as id)
  select m.id, m.sender_id = me.id, m.body, m.created_at, m.read_at
  from public.messages m, me
  where least(m.sender_id, m.recipient_id) = least(me.id, p_other)
    and greatest(m.sender_id, m.recipient_id) = greatest(me.id, p_other)
    and (p_before is null or m.created_at < p_before)
  order by m.created_at desc
  limit least(greatest(coalesce(p_max, 30), 1), 100);
$$;

-- ---------------------------------------------------------------------------
-- mark_read: mark everything the other person sent me as read.
-- Returns how many rows changed.
-- ---------------------------------------------------------------------------
create or replace function public.mark_read(p_other uuid)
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
  update public.messages
     set read_at = now()
   where recipient_id = v_uid and sender_id = p_other and read_at is null;
  get diagnostics v_n = row_count;
  return v_n;
end;
$$;

-- Total unread (for the tab badge).
create or replace function public.unread_message_count()
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::int from public.messages
  where recipient_id = public._require_active_user() and read_at is null;
$$;

revoke all on function public.send_message(uuid, text) from public, anon;
revoke all on function public.get_conversations() from public, anon;
revoke all on function public.get_messages(uuid, timestamptz, int) from public, anon;
revoke all on function public.mark_read(uuid) from public, anon;
revoke all on function public.unread_message_count() from public, anon;
grant execute on function public.send_message(uuid, text) to authenticated;
grant execute on function public.get_conversations() to authenticated;
grant execute on function public.get_messages(uuid, timestamptz, int) to authenticated;
grant execute on function public.mark_read(uuid) to authenticated;
grant execute on function public.unread_message_count() to authenticated;
