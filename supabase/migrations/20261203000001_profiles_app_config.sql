-- Phase 1: profiles + app_config
-- Run once in Supabase Dashboard -> SQL Editor (safe to re-run).
-- Note: this project does NOT auto-grant API access to new tables, so every
-- grant below is explicit. RLS is enabled on every table.

create extension if not exists postgis with schema extensions;

-- ---------------------------------------------------------------------------
-- profiles
-- ---------------------------------------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  username text not null unique
    constraint profiles_username_format check (username ~ '^[a-z0-9_]{3,20}$'),
  display_name text
    constraint profiles_display_name_length check (char_length(display_name) <= 40),
  is_banned boolean not null default false,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

revoke all on public.profiles from anon, authenticated;
-- Signed-in users may read public profile columns (not is_banned).
grant select (id, username, display_name, created_at) on public.profiles to authenticated;
-- Users may only change their own display name.
grant update (display_name) on public.profiles to authenticated;

drop policy if exists profiles_select_authenticated on public.profiles;
create policy profiles_select_authenticated on public.profiles
  for select to authenticated
  using (true);

drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- Create the profile automatically when a user signs up.
-- The app sends username/display_name in the sign-up metadata.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_username text := lower(trim(coalesce(new.raw_user_meta_data ->> 'username', '')));
  v_display  text := nullif(trim(coalesce(new.raw_user_meta_data ->> 'display_name', '')), '');
begin
  if v_username !~ '^[a-z0-9_]{3,20}$' then
    raise exception 'invalid_username' using errcode = '22023';
  end if;
  insert into public.profiles (id, username, display_name)
  values (new.id, v_username, left(v_display, 40));
  return new;
exception
  when unique_violation then
    raise exception 'username_taken' using errcode = '23505';
end;
$$;

revoke all on function public.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Username availability check (used on the sign-up screen, before login).
create or replace function public.is_username_available(p_username text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select lower(trim(p_username)) ~ '^[a-z0-9_]{3,20}$'
     and not exists (
       select 1 from public.profiles where username = lower(trim(p_username))
     );
$$;

revoke all on function public.is_username_available(text) from public;
grant execute on function public.is_username_available(text) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- app_config (readable by everyone, edited only from the dashboard)
-- ---------------------------------------------------------------------------
create table if not exists public.app_config (
  key text primary key,
  value jsonb not null
);

alter table public.app_config enable row level security;

revoke all on public.app_config from anon, authenticated;
grant select on public.app_config to anon, authenticated;

drop policy if exists app_config_read_all on public.app_config;
create policy app_config_read_all on public.app_config
  for select to anon, authenticated
  using (true);

insert into public.app_config (key, value) values
  ('geocoder_base_url',  '"https://nominatim.openstreetmap.org"'),
  ('map_style_url',      '"https://tiles.openfreemap.org/styles/liberty"'),
  ('nsfw_threshold',     '0.6'),
  ('max_gps_accuracy_m', '100'),
  ('nearby_radii_m',     '[1000, 3000, 10000, 30000, 100000]')
on conflict (key) do nothing;
