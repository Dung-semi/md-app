-- Phase 2: posts + RPCs + photos bucket
-- Run once in Supabase Dashboard -> SQL Editor (safe to re-run).
--
-- ANONYMITY RULES (SPEC 8.2, 8.3, 9):
--   * Nobody can SELECT public.posts directly. All reads go through
--     SECURITY DEFINER functions with a fixed search_path.
--   * Functions return author_id / author_username = NULL for anonymous
--     posts unless the caller is the owner (then is_mine = true).
--   * Storage paths are full/<random uuid>.webp and thumb/<random uuid>.webp
--     (no user id). Other users cannot list objects or read owner_id.
--   * No Realtime on posts.

-- ---------------------------------------------------------------------------
-- posts
-- ---------------------------------------------------------------------------
create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  image_path text not null unique,
  thumb_path text not null unique,
  caption text not null default ''
    constraint posts_caption_length check (char_length(caption) <= 200),
  place_label text not null
    constraint posts_place_label_length check (char_length(place_label) between 1 and 80),
  is_anonymous boolean not null default false,
  location extensions.geography(point, 4326) not null,
  accuracy_m real not null,
  taken_at timestamptz not null,
  created_at timestamptz not null default now(),
  report_count int not null default 0,
  is_hidden boolean not null default false
);

create index if not exists posts_location_gix on public.posts using gist (location);
create index if not exists posts_user_taken_idx on public.posts (user_id, taken_at desc);
create index if not exists posts_taken_idx on public.posts (taken_at desc);

alter table public.posts enable row level security;
-- No policies on purpose, and no table privileges for API roles.
revoke all on public.posts from anon, authenticated;

-- ---------------------------------------------------------------------------
-- helpers
-- ---------------------------------------------------------------------------
create or replace function public._config_number(p_key text, p_default numeric)
returns numeric
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select (value #>> '{}')::numeric from public.app_config where key = p_key), p_default);
$$;
revoke all on function public._config_number(text, numeric) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- create_post
-- ---------------------------------------------------------------------------
create or replace function public.create_post(
  p_image_path text,
  p_thumb_path text,
  p_caption text,
  p_place_label text,
  p_is_anonymous boolean,
  p_lat double precision,
  p_lng double precision,
  p_accuracy_m real,
  p_taken_at timestamptz
)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_id uuid;
  v_caption text := coalesce(trim(p_caption), '');
  v_place text := trim(coalesce(p_place_label, ''));
  v_path_re constant text :=
    '^%s/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.webp$';
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  if exists (select 1 from public.profiles where id = v_uid and is_banned) then
    raise exception 'account_banned' using errcode = '42501';
  end if;
  if char_length(v_caption) > 200 then
    raise exception 'caption_too_long' using errcode = '22023';
  end if;
  if char_length(v_place) < 1 or char_length(v_place) > 80 then
    raise exception 'invalid_place_label' using errcode = '22023';
  end if;
  if p_image_path !~ format(v_path_re, 'full') or p_thumb_path !~ format(v_path_re, 'thumb') then
    raise exception 'invalid_path' using errcode = '22023';
  end if;
  if p_lat is null or p_lng is null or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'invalid_location' using errcode = '22023';
  end if;
  if p_accuracy_m is null or p_accuracy_m < 0
     or p_accuracy_m > public._config_number('max_gps_accuracy_m', 100) then
    raise exception 'gps_inaccurate' using errcode = '22023';
  end if;
  if p_taken_at is null or p_taken_at < now() - interval '15 minutes'
     or p_taken_at > now() + interval '1 minute' then
    raise exception 'photo_too_old' using errcode = '22023';
  end if;
  if (select count(*) from public.posts
      where user_id = v_uid and created_at > now() - interval '24 hours') >= 30 then
    raise exception 'daily_post_limit' using errcode = '54000';
  end if;
  -- Both files must exist and have been uploaded by the caller.
  if (select count(*) from storage.objects
      where bucket_id = 'photos'
        and name in (p_image_path, p_thumb_path)
        and owner_id = v_uid::text) <> 2 then
    raise exception 'files_missing' using errcode = '22023';
  end if;

  insert into public.posts (user_id, image_path, thumb_path, caption, place_label,
                            is_anonymous, location, accuracy_m, taken_at)
  values (v_uid, p_image_path, p_thumb_path, v_caption, v_place,
          coalesce(p_is_anonymous, false),
          extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography,
          p_accuracy_m, p_taken_at)
  returning id into v_id;
  return v_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- get_post (detail)
-- ---------------------------------------------------------------------------
create or replace function public.get_post(p_post_id uuid)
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
  is_mine boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    p.id, p.image_path, p.thumb_path, p.caption, p.place_label,
    extensions.st_y(p.location::extensions.geometry),
    extensions.st_x(p.location::extensions.geometry),
    p.taken_at, p.is_anonymous,
    case when p.is_anonymous and p.user_id <> auth.uid() then null else p.user_id end,
    case when p.is_anonymous and p.user_id <> auth.uid() then null else pr.username end,
    case when p.is_anonymous and p.user_id <> auth.uid() then null else pr.display_name end,
    p.user_id = auth.uid()
  from public.posts p
  join public.profiles pr on pr.id = p.user_id
  where p.id = p_post_id
    and auth.uid() is not null
    and (p.user_id = auth.uid() or (not p.is_hidden and not pr.is_banned));
$$;

-- ---------------------------------------------------------------------------
-- get_my_posts ("Ảnh của tôi": includes anonymous posts)
-- ---------------------------------------------------------------------------
create or replace function public.get_my_posts(
  p_before timestamptz default null,
  p_max_count int default 60
)
returns table (
  id uuid,
  thumb_path text,
  place_label text,
  taken_at timestamptz,
  is_anonymous boolean,
  is_hidden boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.thumb_path, p.place_label, p.taken_at, p.is_anonymous, p.is_hidden
  from public.posts p
  where p.user_id = auth.uid()
    and (p_before is null or p.taken_at < p_before)
  order by p.taken_at desc
  limit least(greatest(coalesce(p_max_count, 60), 1), 200);
$$;

-- ---------------------------------------------------------------------------
-- delete_post: owner only; returns the file paths for the app to remove
-- through the Storage API (SQL cannot delete storage files).
-- ---------------------------------------------------------------------------
create or replace function public.delete_post(p_post_id uuid)
returns table (image_path text, thumb_path text)
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  return query
    with d as (
      delete from public.posts p
      where p.id = p_post_id and p.user_id = auth.uid()
      returning p.image_path as img, p.thumb_path as thumb
    )
    select d.img, d.thumb from d;
  if not found then
    raise exception 'post_not_found' using errcode = 'P0002';
  end if;
end;
$$;

-- Function privileges: signed-in users only.
revoke all on function public.create_post(text, text, text, text, boolean, double precision, double precision, real, timestamptz) from public, anon;
revoke all on function public.get_post(uuid) from public, anon;
revoke all on function public.get_my_posts(timestamptz, int) from public, anon;
revoke all on function public.delete_post(uuid) from public, anon;
grant execute on function public.create_post(text, text, text, text, boolean, double precision, double precision, real, timestamptz) to authenticated;
grant execute on function public.get_post(uuid) to authenticated;
grant execute on function public.get_my_posts(timestamptz, int) to authenticated;
grant execute on function public.delete_post(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Storage bucket "photos" (public read by URL; WebP only; <= 500 KB)
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('photos', 'photos', true, 512000, array['image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists photos_insert_authenticated on storage.objects;
create policy photos_insert_authenticated on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'photos'
    and name ~ '^(full|thumb)/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.webp$'
  );

-- SELECT + DELETE only on your own files (needed by the Storage API to
-- delete). Other users see no rows, so they cannot list files or owners.
drop policy if exists photos_select_own on storage.objects;
create policy photos_select_own on storage.objects
  for select to authenticated
  using (bucket_id = 'photos' and owner_id = (select auth.uid()::text));

drop policy if exists photos_delete_own on storage.objects;
create policy photos_delete_own on storage.objects
  for delete to authenticated
  using (bucket_id = 'photos' and owner_id = (select auth.uid()::text));
