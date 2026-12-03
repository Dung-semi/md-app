-- Phase 4: "Gần bạn" feed, comments, reports, banned accounts.
-- Run once in Supabase Dashboard -> SQL Editor (safe to re-run).
--
-- ANONYMITY RULES (SPEC 7.4, 8.2, 9):
--   * comments and reports have NO table privileges for API roles; every
--     read/write goes through SECURITY DEFINER functions (fixed search_path).
--   * get_comments always names the commenter, and never returns anything
--     that says whether a commenter is the post's author (9.5).
--   * No Realtime on comments (9.4).

-- ---------------------------------------------------------------------------
-- comments
-- ---------------------------------------------------------------------------
create table if not exists public.comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  body text not null
    constraint comments_body_length check (char_length(body) between 1 and 500),
  created_at timestamptz not null default now(),
  report_count int not null default 0,
  is_hidden boolean not null default false
);
create index if not exists comments_post_created_idx on public.comments (post_id, created_at);
create index if not exists comments_user_created_idx on public.comments (user_id, created_at desc);

alter table public.comments enable row level security;
revoke all on public.comments from anon, authenticated;

-- ---------------------------------------------------------------------------
-- reports
-- ---------------------------------------------------------------------------
create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles (id) on delete cascade,
  target_type text not null constraint reports_target_type check (target_type in ('post', 'comment')),
  target_id uuid not null,
  reason text not null default ''
    constraint reports_reason_length check (char_length(reason) <= 200),
  created_at timestamptz not null default now(),
  constraint reports_once unique (reporter_id, target_type, target_id)
);
create index if not exists reports_target_idx on public.reports (target_type, target_id);

alter table public.reports enable row level security;
revoke all on public.reports from anon, authenticated;

-- 3 reports from 3 different people -> hide the post/comment (SPEC 7.6).
create or replace function public._on_report_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_n int;
begin
  select count(distinct reporter_id) into v_n
  from public.reports
  where target_type = new.target_type and target_id = new.target_id;

  if new.target_type = 'post' then
    update public.posts
       set report_count = v_n, is_hidden = is_hidden or v_n >= 3
     where id = new.target_id;
  else
    update public.comments
       set report_count = v_n, is_hidden = is_hidden or v_n >= 3
     where id = new.target_id;
  end if;
  return null;
end;
$$;
revoke all on function public._on_report_insert() from public, anon, authenticated;

drop trigger if exists reports_after_insert on public.reports;
create trigger reports_after_insert
  after insert on public.reports
  for each row execute function public._on_report_insert();

-- ---------------------------------------------------------------------------
-- helpers
-- ---------------------------------------------------------------------------
create or replace function public._require_active_user()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  if exists (select 1 from public.profiles where id = v_uid and is_banned) then
    raise exception 'account_banned' using errcode = '42501';
  end if;
  return v_uid;
end;
$$;
revoke all on function public._require_active_user() from public, anon, authenticated;

-- A post other people may see: not hidden, author not banned.
create or replace function public._post_visible(p_post_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.posts p
    join public.profiles pr on pr.id = p.user_id
    where p.id = p_post_id
      and (p.user_id = auth.uid() or (not p.is_hidden and not pr.is_banned))
  );
$$;
revoke all on function public._post_visible(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- count_nearby_posts: for each radius, how many posts (capped at p_cap) are
-- within it. The app picks the smallest radius with >= 10 posts (SPEC 6.2).
-- Excludes the caller's own posts. Returns counts only.
-- ---------------------------------------------------------------------------
create or replace function public.count_nearby_posts(
  p_lat double precision,
  p_lng double precision,
  p_radii_m double precision[],
  p_cap int default 10
)
returns table (radius_m double precision, post_count int)
language sql
stable
security definer
set search_path = ''
as $$
  with c as (
    select extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography as g
  ),
  radii as (
    select distinct least(greatest(r, 1), 100000) as r
    from unnest(coalesce(p_radii_m, '{}'::double precision[])) r
    limit 10
  )
  select radii.r,
         (select count(*)::int from (
            select 1
            from public.posts p
            join public.profiles pr on pr.id = p.user_id
            cross join c
            where p.user_id <> auth.uid()
              and not p.is_hidden
              and not pr.is_banned
              and extensions.st_dwithin(p.location, c.g, radii.r)
            limit least(greatest(coalesce(p_cap, 10), 1), 50)
          ) x)
  from radii
  where auth.uid() is not null
  order by radii.r;
$$;

-- ---------------------------------------------------------------------------
-- get_nearby_posts: "Gần bạn" - newest first within the chosen radius.
-- Excludes the caller's own posts. Author NULL for anonymous posts.
-- ---------------------------------------------------------------------------
create or replace function public.get_nearby_posts(
  p_lat double precision,
  p_lng double precision,
  p_radius_m double precision,
  p_before timestamptz default null,
  p_max_count int default 20
)
returns table (
  id uuid,
  image_path text,
  thumb_path text,
  caption text,
  place_label text,
  lat double precision,
  lng double precision,
  taken_at timestamptz,
  is_anonymous boolean,
  author_id uuid,
  author_username text,
  author_display_name text,
  distance_m double precision,
  comment_count int
)
language sql
stable
security definer
set search_path = ''
as $$
  with c as (
    select extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography as g
  )
  select
    p.id, p.image_path, p.thumb_path, p.caption, p.place_label,
    extensions.st_y(p.location::extensions.geometry),
    extensions.st_x(p.location::extensions.geometry),
    p.taken_at, p.is_anonymous,
    case when p.is_anonymous then null else p.user_id end,
    case when p.is_anonymous then null else pr.username end,
    case when p.is_anonymous then null else pr.display_name end,
    extensions.st_distance(p.location, c.g),
    (select count(*)::int from public.comments cm
       join public.profiles cpr on cpr.id = cm.user_id
      where cm.post_id = p.id and not cm.is_hidden and not cpr.is_banned)
  from public.posts p
  join public.profiles pr on pr.id = p.user_id
  cross join c
  where auth.uid() is not null
    and p.user_id <> auth.uid()
    and not p.is_hidden
    and not pr.is_banned
    and extensions.st_dwithin(p.location, c.g, least(greatest(coalesce(p_radius_m, 1000), 1), 100000))
    and (p_before is null or p.taken_at < p_before)
  order by p.taken_at desc
  limit least(greatest(coalesce(p_max_count, 20), 1), 50);
$$;

-- ---------------------------------------------------------------------------
-- get_comments: oldest first. Always named. can_delete is about the CALLER
-- only (own comment, or caller owns the post); no "is author" flag.
-- ---------------------------------------------------------------------------
create or replace function public.get_comments(
  p_post_id uuid,
  p_after timestamptz default null,
  p_max_count int default 50
)
returns table (
  id uuid,
  body text,
  created_at timestamptz,
  author_id uuid,
  author_username text,
  author_display_name text,
  is_mine boolean,
  can_delete boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  select c.id, c.body, c.created_at,
         c.user_id, pr.username, pr.display_name,
         c.user_id = auth.uid(),
         c.user_id = auth.uid() or p.user_id = auth.uid()
  from public.comments c
  join public.profiles pr on pr.id = c.user_id
  join public.posts p on p.id = c.post_id
  where c.post_id = p_post_id
    and auth.uid() is not null
    and public._post_visible(p_post_id)
    and (c.user_id = auth.uid() or (not c.is_hidden and not pr.is_banned))
    and (p_after is null or c.created_at > p_after)
  order by c.created_at, c.id
  limit least(greatest(coalesce(p_max_count, 50), 1), 100);
$$;

-- ---------------------------------------------------------------------------
-- add_comment: 1-500 chars, <= 100 per 24 h, post visible, not banned.
-- ---------------------------------------------------------------------------
create or replace function public.add_comment(p_post_id uuid, p_body text)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public._require_active_user();
  v_body text := trim(coalesce(p_body, ''));
  v_id uuid;
begin
  if char_length(v_body) < 1 or char_length(v_body) > 500 then
    raise exception 'invalid_comment' using errcode = '22023';
  end if;
  if not public._post_visible(p_post_id) then
    raise exception 'post_not_found' using errcode = 'P0002';
  end if;
  if (select count(*) from public.comments
      where user_id = v_uid and created_at > now() - interval '24 hours') >= 100 then
    raise exception 'daily_comment_limit' using errcode = '54000';
  end if;
  insert into public.comments (post_id, user_id, body)
  values (p_post_id, v_uid, v_body)
  returning id into v_id;
  return v_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- delete_comment: the commenter, or the owner of the post.
-- ---------------------------------------------------------------------------
create or replace function public.delete_comment(p_comment_id uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  delete from public.comments c
  using public.posts p
  where c.id = p_comment_id
    and p.id = c.post_id
    and (c.user_id = auth.uid() or p.user_id = auth.uid());
  if not found then
    raise exception 'comment_not_found' using errcode = 'P0002';
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- report: once per person per target; not your own content.
-- Returns true if this was a new report, false if already reported.
-- ---------------------------------------------------------------------------
create or replace function public.report(
  p_target_type text,
  p_target_id uuid,
  p_reason text default ''
)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public._require_active_user();
  v_owner uuid;
  v_reason text := left(trim(coalesce(p_reason, '')), 200);
begin
  if p_target_type = 'post' then
    if not public._post_visible(p_target_id) then
      raise exception 'post_not_found' using errcode = 'P0002';
    end if;
    select user_id into v_owner from public.posts where id = p_target_id;
  elsif p_target_type = 'comment' then
    select c.user_id into v_owner
    from public.comments c
    join public.profiles pr on pr.id = c.user_id
    where c.id = p_target_id
      and not c.is_hidden and not pr.is_banned
      and public._post_visible(c.post_id);
    if v_owner is null then
      raise exception 'comment_not_found' using errcode = 'P0002';
    end if;
  else
    raise exception 'invalid_target' using errcode = '22023';
  end if;

  if v_owner = v_uid then
    raise exception 'cannot_report_own' using errcode = '22023';
  end if;

  insert into public.reports (reporter_id, target_type, target_id, reason)
  values (v_uid, p_target_type, p_target_id, v_reason)
  on conflict on constraint reports_once do nothing;
  return found;
end;
$$;

-- ---------------------------------------------------------------------------
-- am_i_banned: lets the app explain why posting/commenting fails.
-- ---------------------------------------------------------------------------
create or replace function public.am_i_banned()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select is_banned from public.profiles where id = auth.uid()), false);
$$;

-- Function privileges: signed-in users only.
revoke all on function public.count_nearby_posts(double precision, double precision, double precision[], int) from public, anon;
revoke all on function public.get_nearby_posts(double precision, double precision, double precision, timestamptz, int) from public, anon;
revoke all on function public.get_comments(uuid, timestamptz, int) from public, anon;
revoke all on function public.add_comment(uuid, text) from public, anon;
revoke all on function public.delete_comment(uuid) from public, anon;
revoke all on function public.report(text, uuid, text) from public, anon;
revoke all on function public.am_i_banned() from public, anon;
grant execute on function public.count_nearby_posts(double precision, double precision, double precision[], int) to authenticated;
grant execute on function public.get_nearby_posts(double precision, double precision, double precision, timestamptz, int) to authenticated;
grant execute on function public.get_comments(uuid, timestamptz, int) to authenticated;
grant execute on function public.add_comment(uuid, text) to authenticated;
grant execute on function public.delete_comment(uuid) to authenticated;
grant execute on function public.report(text, uuid, text) to authenticated;
grant execute on function public.am_i_banned() to authenticated;
