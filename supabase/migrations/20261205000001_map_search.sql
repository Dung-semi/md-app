-- Phase 3: map pins, "Xem vị trí" and place-label search.
-- Run once in Supabase Dashboard -> SQL Editor (safe to re-run).
-- Same anonymity rules as phase 2: SECURITY DEFINER, fixed search_path,
-- author fields NULL for other people's anonymous posts, signed-in only.

create extension if not exists unaccent with schema extensions;

-- Lower-case, accent-free text for search ("Phở Lệ" -> "pho le").
-- Two-argument unaccent so it works with an empty search_path.
create or replace function public._fold(p text)
returns text
language sql
immutable
parallel safe
set search_path = ''
as $$
  select lower(extensions.unaccent('extensions.unaccent'::regdictionary, coalesce(p, '')));
$$;
revoke all on function public._fold(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- get_posts_in_bbox: pins for the visible map area (newest first, <= 300).
-- Returns no author information at all.
-- friends_only: friendships arrive in phase 5; until then it returns nothing.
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
    and not coalesce(p_friends_only, false)
    and not p.is_hidden
    and not pr.is_banned
    and p.location operator(extensions.&&) extensions.st_makeenvelope(
          greatest(p_min_lng, -180), greatest(p_min_lat, -90),
          least(p_max_lng, 180), least(p_max_lat, 90), 4326)::extensions.geography
  order by p.taken_at desc
  limit least(greatest(coalesce(p_max_count, 300), 1), 300);
$$;

-- ---------------------------------------------------------------------------
-- get_posts_at: "Xem vị trí" - every post within radius (default 50 m).
-- ---------------------------------------------------------------------------
create or replace function public.get_posts_at(
  p_lat double precision,
  p_lng double precision,
  p_radius_m double precision default 50,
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
  is_mine boolean,
  distance_m double precision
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
    case when p.is_anonymous and p.user_id <> auth.uid() then null else p.user_id end,
    case when p.is_anonymous and p.user_id <> auth.uid() then null else pr.username end,
    case when p.is_anonymous and p.user_id <> auth.uid() then null else pr.display_name end,
    p.user_id = auth.uid(),
    extensions.st_distance(p.location, c.g)
  from public.posts p
  join public.profiles pr on pr.id = p.user_id
  cross join c
  where auth.uid() is not null
    and not p.is_hidden
    and not pr.is_banned
    and extensions.st_dwithin(p.location, c.g, least(greatest(coalesce(p_radius_m, 50), 1), 500))
    and (p_before is null or p.taken_at < p_before)
  order by p.taken_at desc
  limit least(greatest(coalesce(p_max_count, 20), 1), 50);
$$;

-- ---------------------------------------------------------------------------
-- search_place_labels: "Trong MD" results. Case- and accent-insensitive.
-- One row per distinct label, located at its newest post. Max 10.
-- ---------------------------------------------------------------------------
create or replace function public.search_place_labels(p_q text)
returns table (
  place_label text,
  lat double precision,
  lng double precision,
  post_count bigint
)
language sql
stable
security definer
set search_path = ''
as $$
  with q as (select public._fold(trim(p_q)) as s),
  hits as (
    select p.place_label, p.location, p.taken_at,
           public._fold(p.place_label) as k
    from public.posts p
    join public.profiles pr on pr.id = p.user_id
    cross join q
    where auth.uid() is not null
      and char_length(q.s) between 2 and 80
      and not p.is_hidden
      and not pr.is_banned
      and public._fold(p.place_label) like '%' || replace(replace(replace(q.s, '\', '\\'), '%', '\%'), '_', '\_') || '%'
  ),
  grouped as (
    select distinct on (h.k)
           h.k, h.place_label, h.location, h.taken_at,
           count(*) over (partition by h.k) as n
    from hits h
    order by h.k, h.taken_at desc
  )
  select g.place_label,
         extensions.st_y(g.location::extensions.geometry),
         extensions.st_x(g.location::extensions.geometry),
         g.n
  from grouped g
  order by g.n desc, g.taken_at desc
  limit 10;
$$;

revoke all on function public.get_posts_in_bbox(double precision, double precision, double precision, double precision, boolean, int) from public, anon;
revoke all on function public.get_posts_at(double precision, double precision, double precision, timestamptz, int) from public, anon;
revoke all on function public.search_place_labels(text) from public, anon;
grant execute on function public.get_posts_in_bbox(double precision, double precision, double precision, double precision, boolean, int) to authenticated;
grant execute on function public.get_posts_at(double precision, double precision, double precision, timestamptz, int) to authenticated;
grant execute on function public.search_place_labels(text) to authenticated;
