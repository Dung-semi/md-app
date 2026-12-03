-- Anonymity / RLS test (SPEC section 9). Run in Supabase SQL Editor.
-- Creates two fake users A and B, makes A post anonymously, then checks
-- that B can never learn A's identity. EVERYTHING IS ROLLED BACK at the end:
-- the script always finishes with an error box. Read its message:
--   "ALL ANONYMITY TESTS PASSED ..."  -> good
--   "ANON TEST FAILED: ..."            -> something leaks, fix before shipping
-- Re-run after every migration change.

do $$
declare
  a uuid := gen_random_uuid();
  b uuid := gen_random_uuid();
  a_name text := 'zz_test_a_' || substr(replace(a::text, '-', ''), 1, 8);
  b_name text := 'zz_test_b_' || substr(replace(b::text, '-', ''), 1, 8);
  img text := 'full/' || gen_random_uuid() || '.webp';
  thm text := 'thumb/' || gen_random_uuid() || '.webp';
  img2 text := 'full/' || gen_random_uuid() || '.webp';
  thm2 text := 'thumb/' || gen_random_uuid() || '.webp';
  anon_post uuid;
  open_post uuid;
  r record;
  n int;
  msg text;
  passed int := 0;
begin
  -- ---------- setup (as postgres) ----------
  insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
  values
    (a, 'authenticated', 'authenticated', a_name || '@example.test',
     jsonb_build_object('username', a_name), now(), now()),
    (b, 'authenticated', 'authenticated', b_name || '@example.test',
     jsonb_build_object('username', b_name), now(), now());

  insert into storage.objects (bucket_id, name, owner, owner_id)
  values ('photos', img, a, a::text), ('photos', thm, a, a::text),
         ('photos', img2, a, a::text), ('photos', thm2, a, a::text);

  -- ---------- A creates one anonymous and one public post ----------
  perform set_config('request.jwt.claims',
    json_build_object('sub', a, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  anon_post := public.create_post(img, thm, 'secret caption', 'Test place', true,
                                  10.7769, 106.7009, 10, now());
  open_post := public.create_post(img2, thm2, 'public caption', 'Test place 2', false,
                                  10.7770, 106.7010, 10, now());

  -- T5: owner sees own identity + is_mine
  select * into r from public.get_post(anon_post);
  if r.author_id is distinct from a or r.is_mine is not true then
    raise exception 'ANON TEST FAILED: owner cannot see own anonymous post as mine';
  end if;
  passed := passed + 1;

  -- T6a: owner sees anonymous post in get_my_posts with the flag
  select count(*) into n from public.get_my_posts() g
   where g.id = anon_post and g.is_anonymous;
  if n <> 1 then raise exception 'ANON TEST FAILED: anonymous post missing from owner''s get_my_posts'; end if;
  passed := passed + 1;

  -- ---------- switch to B ----------
  execute 'reset role';
  perform set_config('request.jwt.claims',
    json_build_object('sub', b, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';

  -- 9.1: RPC hides author of anonymous post
  select * into r from public.get_post(anon_post);
  if r.id is null then raise exception 'ANON TEST FAILED: B cannot read the public anonymous post'; end if;
  if r.author_id is not null or r.author_username is not null
     or r.author_display_name is not null or r.is_mine then
    raise exception 'ANON TEST FAILED (9.1): get_post leaks author of anonymous post';
  end if;
  if row_to_json(r)::text like '%' || a::text || '%' or row_to_json(r)::text like '%' || a_name || '%' then
    raise exception 'ANON TEST FAILED (9.1): A''s id/username appears in get_post output';
  end if;
  passed := passed + 1;

  -- sanity: non-anonymous post shows the author
  select * into r from public.get_post(open_post);
  if r.author_username is distinct from a_name then
    raise exception 'ANON TEST FAILED: public post does not show its author';
  end if;
  passed := passed + 1;

  -- Phase 3: get_posts_at hides the author of the anonymous post
  select count(*) into n from public.get_posts_at(10.7769, 106.7009, 50) g
   where g.id = anon_post;
  if n <> 1 then raise exception 'ANON TEST FAILED: get_posts_at misses the anonymous post'; end if;
  for r in select * from public.get_posts_at(10.7769, 106.7009, 50) g where g.id = anon_post loop
    if r.author_id is not null or r.author_username is not null
       or r.author_display_name is not null or r.is_mine
       or row_to_json(r)::text like '%' || a::text || '%'
       or row_to_json(r)::text like '%' || a_name || '%' then
      raise exception 'ANON TEST FAILED (9.1): get_posts_at leaks author of anonymous post';
    end if;
  end loop;
  passed := passed + 1;

  -- Phase 3: map pins carry no author information
  select count(*) into n from public.get_posts_in_bbox(10.7, 106.6, 10.8, 106.8) g
   where g.id = anon_post;
  if n <> 1 then raise exception 'ANON TEST FAILED: get_posts_in_bbox misses the anonymous post'; end if;
  for r in select * from public.get_posts_in_bbox(10.7, 106.6, 10.8, 106.8) loop
    if row_to_json(r)::text like '%' || a::text || '%' then
      raise exception 'ANON TEST FAILED (9.1): get_posts_in_bbox leaks a user id';
    end if;
  end loop;
  passed := passed + 1;

  -- Phase 3: friends filter returns nothing until friendships exist (9.7)
  select count(*) into n from public.get_posts_in_bbox(10.7, 106.6, 10.8, 106.8, true) g
   where g.id = anon_post;
  if n <> 0 then raise exception 'ANON TEST FAILED (9.7): friends filter returns an anonymous post'; end if;
  passed := passed + 1;

  -- Phase 3: place search finds the label (accent-insensitive) without ids
  select count(*) into n from public.search_place_labels('TEST PLACE') s;
  if n < 1 then raise exception 'ANON TEST FAILED: search_place_labels finds nothing'; end if;
  for r in select * from public.search_place_labels('test place') loop
    if row_to_json(r)::text like '%' || a::text || '%' then
      raise exception 'ANON TEST FAILED: search_place_labels leaks a user id';
    end if;
  end loop;
  passed := passed + 1;

  -- 9.2: direct SELECT on posts is denied
  begin
    select count(*) into n from public.posts;
    raise exception 'ANON TEST FAILED (9.2): B can SELECT public.posts directly';
  exception when insufficient_privilege then
    passed := passed + 1;
  end;

  -- 9.2: direct UPDATE/DELETE on posts is denied
  begin
    update public.posts set caption = 'x' where id = anon_post;
    raise exception 'ANON TEST FAILED (9.2): B can UPDATE public.posts';
  exception when insufficient_privilege then
    passed := passed + 1;
  end;

  -- 9.3: paths contain no user id
  if img like '%' || a::text || '%' or thm like '%' || a::text || '%' then
    raise exception 'ANON TEST FAILED (9.3): storage path contains user id';
  end if;
  passed := passed + 1;

  -- 9.3: B cannot list A's files or read owner_id
  select count(*) into n from storage.objects
   where bucket_id = 'photos' and name in (img, thm, img2, thm2);
  if n <> 0 then raise exception 'ANON TEST FAILED (9.3): B can see A''s storage objects / owner'; end if;
  passed := passed + 1;

  -- B's own list does not contain A's posts
  select count(*) into n from public.get_my_posts() g where g.id in (anon_post, open_post);
  if n <> 0 then raise exception 'ANON TEST FAILED: A''s posts appear in B''s get_my_posts'; end if;
  passed := passed + 1;

  -- 9.8: B deleting A's post fails, error does not contain A's id
  begin
    perform * from public.delete_post(anon_post);
    raise exception 'ANON TEST FAILED: B deleted A''s post';
  exception when others then
    msg := sqlerrm;
    if msg like 'ANON TEST FAILED%' then raise; end if;
    if msg like '%' || a::text || '%' then
      raise exception 'ANON TEST FAILED (9.8): error message contains A''s id';
    end if;
    passed := passed + 1;
  end;

  -- B cannot create a post pointing at A's files
  begin
    perform public.create_post(img, thm, '', 'x', false, 10, 106, 10, now());
    raise exception 'ANON TEST FAILED: B created a post using A''s files';
  exception when others then
    if sqlerrm like 'ANON TEST FAILED%' then raise; end if;
    passed := passed + 1;
  end;

  -- profiles: is_banned is not readable by other users
  begin
    select count(*) into n from public.profiles where is_banned;
    raise exception 'ANON TEST FAILED: B can read profiles.is_banned';
  exception when insufficient_privilege then
    passed := passed + 1;
  end;

  -- ---------- signed-out (anon) role ----------
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('role', 'anon')::text, true);
  execute 'set local role anon';
  begin
    perform * from public.get_post(anon_post);
    raise exception 'ANON TEST FAILED: anon role can call get_post';
  exception when insufficient_privilege then
    passed := passed + 1;
  end;
  begin
    perform * from public.get_posts_in_bbox(-90, -180, 90, 180);
    raise exception 'ANON TEST FAILED: anon role can call get_posts_in_bbox';
  exception when insufficient_privilege then
    passed := passed + 1;
  end;
  execute 'reset role';

  -- 9.4: no Realtime on posts/comments
  select count(*) into n from pg_publication_tables
   where pubname = 'supabase_realtime' and schemaname = 'public'
     and tablename in ('posts', 'comments');
  if n <> 0 then raise exception 'ANON TEST FAILED (9.4): Realtime enabled on posts/comments'; end if;
  passed := passed + 1;

  raise exception 'ALL ANONYMITY TESTS PASSED (% checks). All test data rolled back.', passed;
end
$$;
