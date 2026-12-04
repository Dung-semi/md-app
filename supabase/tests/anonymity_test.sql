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
  c uuid := gen_random_uuid();
  d uuid := gen_random_uuid();
  a_comment uuid;
  b_comment uuid;
  keys text;
  ok boolean;
  b_msg uuid;
  g uuid := gen_random_uuid();
begin
  -- ---------- setup (as postgres) ----------
  insert into auth.users (id, aud, role, email, raw_user_meta_data, created_at, updated_at)
  values
    (a, 'authenticated', 'authenticated', a_name || '@example.test',
     jsonb_build_object('username', a_name), now(), now()),
    (b, 'authenticated', 'authenticated', b_name || '@example.test',
     jsonb_build_object('username', b_name), now(), now()),
    (c, 'authenticated', 'authenticated', 'zz_c_' || substr(replace(c::text, '-', ''), 1, 8) || '@example.test',
     jsonb_build_object('username', 'zz_test_c_' || substr(replace(c::text, '-', ''), 1, 8)), now(), now()),
    (d, 'authenticated', 'authenticated', 'zz_d_' || substr(replace(d::text, '-', ''), 1, 8) || '@example.test',
     jsonb_build_object('username', 'zz_test_d_' || substr(replace(d::text, '-', ''), 1, 8)), now(), now());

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

  -- Phase 4: A comments on their own anonymous post
  a_comment := public.add_comment(anon_post, 'comment by the anonymous author');
  -- Likes: A likes their own anonymous post
  perform * from public.set_like(anon_post, true);

  -- Phase 4: "Gần bạn" never shows the caller's own posts
  select count(*) into n from public.get_nearby_posts(10.7769, 106.7009, 1000) g
   where g.id in (anon_post, open_post);
  if n <> 0 then raise exception 'ANON TEST FAILED: get_nearby_posts shows the caller''s own posts'; end if;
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

  -- ---------- Phase 8.5: "Dùng thử" guest (Supabase anonymous sign-in) ----------
  execute 'reset role';
  insert into auth.users (id, aud, role, is_anonymous, raw_user_meta_data, created_at, updated_at)
  values (g, 'authenticated', 'authenticated', true,
          jsonb_build_object('username', 'khach_' || substr(replace(g::text, '-', ''), 1, 6),
                             'display_name', 'Khách'), now(), now());
  perform set_config('request.jwt.claims',
    json_build_object('sub', g, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  execute 'set local role authenticated';
  -- guest cannot read the posts table directly
  begin
    select count(*) into n from public.posts;
    raise exception 'ANON TEST FAILED (8.5): guest can SELECT posts directly';
  exception when insufficient_privilege then
    passed := passed + 1;
  end;
  -- guest gets the anonymous post without its author
  select * into r from public.get_post(anon_post);
  if r.id is null then raise exception 'ANON TEST FAILED (8.5): guest cannot read the anonymous post'; end if;
  if r.author_id is not null or r.author_username is not null
     or r.author_display_name is not null or r.is_mine
     or row_to_json(r)::text like '%' || a::text || '%' or row_to_json(r)::text like '%' || a_name || '%' then
    raise exception 'ANON TEST FAILED (8.5): get_post leaks the anonymous author to a guest';
  end if;
  passed := passed + 1;
  -- guest has a profile like everyone else (trigger ran)
  execute 'reset role';
  select count(*) into n from public.profiles where id = g and username like 'khach_%';
  if n <> 1 then raise exception 'ANON TEST FAILED (8.5): guest profile not created'; end if;
  passed := passed + 1;
  -- back to B for the remaining checks
  perform set_config('request.jwt.claims',
    json_build_object('sub', b, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';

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

  -- ---------- Phase 4 (still B) ----------
  -- get_nearby_posts hides the author of the anonymous post
  select count(*) into n from public.get_nearby_posts(10.7769, 106.7009, 1000) g
   where g.id = anon_post;
  if n <> 1 then raise exception 'ANON TEST FAILED: get_nearby_posts misses the anonymous post'; end if;
  for r in select * from public.get_nearby_posts(10.7769, 106.7009, 1000) g where g.id = anon_post loop
    if r.author_id is not null or r.author_username is not null or r.author_display_name is not null
       or row_to_json(r)::text like '%' || a::text || '%'
       or row_to_json(r)::text like '%' || a_name || '%' then
      raise exception 'ANON TEST FAILED (9.1): get_nearby_posts leaks author of anonymous post';
    end if;
  end loop;
  passed := passed + 1;

  -- count_nearby_posts returns only counts
  for r in select * from public.count_nearby_posts(10.7769, 106.7009, array[1000, 3000]) loop
    if row_to_json(r)::text like '%' || a::text || '%' then
      raise exception 'ANON TEST FAILED: count_nearby_posts leaks a user id';
    end if;
  end loop;
  passed := passed + 1;

  -- 9.5: comments carry no "is author" flag. A's comment on A's anonymous
  -- post must look exactly like any other person's comment to B.
  b_comment := public.add_comment(anon_post, 'comment by B');
  for r in select * from public.get_comments(anon_post) loop
    select string_agg(k, ',' order by k) into keys from json_object_keys(row_to_json(r)) k;
    if keys <> 'author_display_name,author_id,author_username,body,can_delete,created_at,id,is_mine' then
      raise exception 'ANON TEST FAILED (9.5): get_comments returns unexpected columns: %', keys;
    end if;
    if r.id = a_comment and (r.is_mine or r.can_delete) then
      raise exception 'ANON TEST FAILED (9.5): A''s comment is flagged differently to B';
    end if;
    if r.id = b_comment and not (r.is_mine and r.can_delete) then
      raise exception 'ANON TEST FAILED: B''s own comment is not marked as B''s';
    end if;
  end loop;
  select count(*) into n from public.get_comments(anon_post);
  if n <> 2 then raise exception 'ANON TEST FAILED: get_comments returns % rows, expected 2', n; end if;
  passed := passed + 1;

  -- B cannot delete A's comment
  begin
    perform public.delete_comment(a_comment);
    raise exception 'ANON TEST FAILED: B deleted A''s comment';
  exception when others then
    if sqlerrm like 'ANON TEST FAILED%' then raise; end if;
    passed := passed + 1;
  end;

  -- No direct access to comments / reports tables
  begin
    select count(*) into n from public.comments;
    raise exception 'ANON TEST FAILED: B can SELECT public.comments directly';
  exception when insufficient_privilege then
    passed := passed + 1;
  end;
  begin
    select count(*) into n from public.reports;
    raise exception 'ANON TEST FAILED: B can SELECT public.reports directly';
  exception when insufficient_privilege then
    passed := passed + 1;
  end;

  -- Likes: B only sees a count and its own state, never who liked
  for r in select * from public.get_like_state(array[anon_post]) loop
    select string_agg(k, ',' order by k) into keys from json_object_keys(row_to_json(r)) k;
    if keys <> 'like_count,liked_by_me,post_id' then
      raise exception 'ANON TEST FAILED: get_like_state returns unexpected columns: %', keys;
    end if;
    if r.like_count <> 1 or r.liked_by_me then
      raise exception 'ANON TEST FAILED: like state wrong for B (count %, mine %)', r.like_count, r.liked_by_me;
    end if;
    if row_to_json(r)::text like '%' || a::text || '%' then
      raise exception 'ANON TEST FAILED: get_like_state leaks A''s id';
    end if;
  end loop;
  select * into r from public.set_like(anon_post, true);
  if r.like_count <> 2 or not r.liked_by_me then
    raise exception 'ANON TEST FAILED: B could not like the post';
  end if;
  select * into r from public.set_like(anon_post, false);
  if r.like_count <> 1 or r.liked_by_me then
    raise exception 'ANON TEST FAILED: B could not unlike the post';
  end if;
  begin
    select count(*) into n from public.likes;
    raise exception 'ANON TEST FAILED: B can SELECT public.likes directly';
  exception when insufficient_privilege then
    passed := passed + 1;
  end;
  passed := passed + 1;

  -- Reports: once per person
  if public.report('post', anon_post, 'test') is not true then
    raise exception 'ANON TEST FAILED: first report not accepted';
  end if;
  if public.report('post', anon_post, 'test') is not false then
    raise exception 'ANON TEST FAILED: duplicate report counted';
  end if;
  passed := passed + 1;

  -- Phase 5: before being friends, B sees none of A's posts on A's profile
  select count(*) into n from public.get_user_posts(a);
  if n <> 0 then raise exception 'ANON TEST FAILED: non-friend can read get_user_posts'; end if;
  -- B sends A a friend request
  if public.send_friend_request(a) <> 'outgoing' then
    raise exception 'ANON TEST FAILED: friend request not created';
  end if;
  begin
    select count(*) into n from public.friendships;
    raise exception 'ANON TEST FAILED: B can SELECT public.friendships directly';
  exception when insufficient_privilege then
    passed := passed + 1;
  end;

  -- ---------- A: delete B's comment on A's own post (post owner may) ----------
  execute 'reset role';
  perform set_config('request.jwt.claims',
    json_build_object('sub', a, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  perform public.delete_comment(b_comment);
  select count(*) into n from public.get_comments(anon_post) g where g.id = b_comment;
  if n <> 0 then raise exception 'ANON TEST FAILED: post owner could not delete a comment'; end if;
  passed := passed + 1;

  -- A cannot report their own post; error must not reveal ids
  begin
    perform public.report('post', anon_post, '');
    raise exception 'ANON TEST FAILED: owner reported own post';
  exception when others then
    if sqlerrm like 'ANON TEST FAILED%' then raise; end if;
    passed := passed + 1;
  end;

  -- Phase 5: A sees B's request and accepts it
  select count(*) into n from public.get_friend_requests() g
   where g.id = b and g.direction = 'incoming';
  if n <> 1 then raise exception 'ANON TEST FAILED: A does not see B''s friend request'; end if;
  if public.respond_friend_request(b, true) <> 'friends' then
    raise exception 'ANON TEST FAILED: A could not accept B''s request';
  end if;
  passed := passed + 1;

  -- ---------- B (now A's friend): 9.7 ----------
  execute 'reset role';
  perform set_config('request.jwt.claims',
    json_build_object('sub', b, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  select count(*) into n from public.get_friends() g where g.id = a;
  if n <> 1 then raise exception 'ANON TEST FAILED: A missing from B''s friends'; end if;
  select count(*) into n from public.get_user_posts(a) g where g.id = open_post;
  if n <> 1 then raise exception 'ANON TEST FAILED: friend cannot see A''s public post on A''s profile'; end if;
  select count(*) into n from public.get_user_posts(a) g where g.id = anon_post;
  if n <> 0 then raise exception 'ANON TEST FAILED (9.7): get_user_posts returns A''s anonymous post'; end if;
  passed := passed + 1;
  select count(*) into n from public.get_posts_in_bbox(10.7, 106.6, 10.8, 106.8, true) g where g.id = open_post;
  if n <> 1 then raise exception 'ANON TEST FAILED: friends map filter misses A''s public post'; end if;
  select count(*) into n from public.get_posts_in_bbox(10.7, 106.6, 10.8, 106.8, true) g where g.id = anon_post;
  if n <> 0 then raise exception 'ANON TEST FAILED (9.7): friends map filter shows A''s anonymous post'; end if;
  passed := passed + 1;

  -- ---------- C and D report -> 3 reporters -> hidden ----------
  execute 'reset role';
  perform set_config('request.jwt.claims',
    json_build_object('sub', c, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  -- Phase 5: stranger C only sees A's name, no posts, no relation
  select count(*) into n from public.get_user_posts(a);
  if n <> 0 then raise exception 'ANON TEST FAILED: stranger C can read A''s profile posts'; end if;
  select * into r from public.get_profile(a);
  if r.username is distinct from a_name or r.relation <> 'none' then
    raise exception 'ANON TEST FAILED: get_profile wrong for a stranger';
  end if;
  select count(*) into n from public.search_users(left(a_name, 10)) s where s.id = a;
  if n <> 1 then raise exception 'ANON TEST FAILED: search_users cannot find A by prefix'; end if;
  select count(*) into n from public.get_posts_in_bbox(10.7, 106.6, 10.8, 106.8, true);
  if n <> 0 then raise exception 'ANON TEST FAILED: friends filter shows posts to a user with no friends'; end if;
  passed := passed + 1;
  perform public.report('post', anon_post, '');
  select count(*) into n from public.get_post(anon_post);
  if n <> 1 then raise exception 'ANON TEST FAILED: post hidden after only 2 reports'; end if;

  execute 'reset role';
  perform set_config('request.jwt.claims',
    json_build_object('sub', d, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  perform public.report('post', anon_post, '');
  select count(*) into n from public.get_post(anon_post);
  if n <> 0 then raise exception 'ANON TEST FAILED: post still visible after 3 reports'; end if;
  select count(*) into n from public.get_nearby_posts(10.7769, 106.7009, 1000) g where g.id = anon_post;
  if n <> 0 then raise exception 'ANON TEST FAILED: hidden post still in get_nearby_posts'; end if;
  select count(*) into n from public.get_posts_in_bbox(10.7, 106.6, 10.8, 106.8) g where g.id = anon_post;
  if n <> 0 then raise exception 'ANON TEST FAILED: hidden post still on the map'; end if;
  passed := passed + 1;

  -- ---------- Phase 6: messages (friends only, RLS, read state) ----------
  -- A and B are accepted friends at this point.
  execute 'reset role';
  perform set_config('request.jwt.claims',
    json_build_object('sub', b, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  select s.id into b_msg from public.send_message(a, 'hello A') s;
  select count(*) into n from public.messages;
  if b_msg is null or n <> 1 then
    raise exception 'ANON TEST FAILED: B cannot send to friend A or cannot read own message';
  end if;
  ok := false;
  begin
    update public.messages set body = 'edited' where id = b_msg;
  exception when insufficient_privilege then ok := true;
  end;
  if not ok then raise exception 'ANON TEST FAILED: messages can be updated directly'; end if;
  passed := passed + 1;

  -- C (stranger): cannot send, cannot read A-B messages, cannot insert directly
  execute 'reset role';
  perform set_config('request.jwt.claims',
    json_build_object('sub', c, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  ok := false;
  begin
    perform public.send_message(a, 'hi from stranger');
  exception when others then ok := sqlerrm = 'not_friends';
  end;
  if not ok then raise exception 'ANON TEST FAILED: stranger can message A'; end if;
  select count(*) into n from public.messages;
  if n <> 0 then raise exception 'ANON TEST FAILED: stranger can read other people''s messages'; end if;
  select count(*) into n from public.get_messages(a);
  if n <> 0 then raise exception 'ANON TEST FAILED: get_messages leaks to a stranger'; end if;
  ok := false;
  begin
    insert into public.messages (sender_id, recipient_id, body) values (c, a, 'direct');
  exception when insufficient_privilege then ok := true;
  end;
  if not ok then raise exception 'ANON TEST FAILED: messages can be inserted directly'; end if;
  passed := passed + 1;

  -- A: sees the conversation with 1 unread, marks it read
  execute 'reset role';
  perform set_config('request.jwt.claims',
    json_build_object('sub', a, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  select * into r from public.get_conversations() g where g.user_id = b;
  if r.unread_count <> 1 or r.last_body <> 'hello A' or r.last_from_me or not r.is_friend then
    raise exception 'ANON TEST FAILED: get_conversations wrong for recipient';
  end if;
  if public.unread_message_count() <> 1 then
    raise exception 'ANON TEST FAILED: unread_message_count wrong';
  end if;
  -- Separate statements: a STABLE function in the same statement would
  -- still see the snapshot from before mark_read ran.
  n := public.mark_read(b);
  if n <> 1 then raise exception 'ANON TEST FAILED: mark_read changed % rows, expected 1', n; end if;
  if public.unread_message_count() <> 0 then
    raise exception 'ANON TEST FAILED: mark_read did not clear unread';
  end if;
  passed := passed + 1;

  -- A unfriends B: B can no longer send, but still reads old messages
  perform public.remove_friend(b);
  execute 'reset role';
  perform set_config('request.jwt.claims',
    json_build_object('sub', b, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  ok := false;
  begin
    perform public.send_message(a, 'after unfriend');
  exception when others then ok := sqlerrm = 'not_friends';
  end;
  if not ok then raise exception 'ANON TEST FAILED: can still message after unfriending'; end if;
  select count(*) into n from public.get_messages(a);
  if n <> 1 then raise exception 'ANON TEST FAILED: old messages gone after unfriending'; end if;
  passed := passed + 1;

  -- ---------- Phase 7 (9.6): notifications about posts go to the owner only ----------
  execute 'reset role';
  -- server-side truth: every comment notification for the anonymous post is for A
  select count(*) into n from public.notifications
   where type = 'comment' and ref_id = anon_post and user_id <> a;
  if n <> 0 then raise exception 'ANON TEST FAILED (9.6): someone other than the owner got a notification about the anonymous post'; end if;
  -- A's own comment made no notification; B's comment made exactly one
  select count(*) into n from public.notifications
   where type = 'comment' and ref_id = anon_post and user_id = a;
  if n <> 1 then raise exception 'ANON TEST FAILED (9.6): owner should have exactly 1 comment notification, got %', n; end if;
  passed := passed + 1;

  perform set_config('request.jwt.claims',
    json_build_object('sub', a, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  select count(*) into n from public.get_notifications() g
   where g.type = 'comment' and g.ref_id = anon_post and g.actor_id = b;
  if n <> 1 then raise exception 'ANON TEST FAILED: owner does not see the comment notification'; end if;
  select count(*) into n from public.get_notifications() g where g.type = 'friend_request' and g.actor_id = b;
  if n <> 1 then raise exception 'ANON TEST FAILED: friend request notification missing'; end if;
  if public.unread_notification_count() < 2 then
    raise exception 'ANON TEST FAILED: unread_notification_count too low';
  end if;
  n := public.mark_notifications_read();
  if public.unread_notification_count() <> 0 then
    raise exception 'ANON TEST FAILED: mark_notifications_read did not clear';
  end if;
  passed := passed + 1;

  -- B (a commenter, not the owner) and C get nothing that points at A's posts
  execute 'reset role';
  perform set_config('request.jwt.claims',
    json_build_object('sub', b, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  select count(*) into n from public.get_notifications() g where g.ref_id in (anon_post, open_post);
  if n <> 0 then raise exception 'ANON TEST FAILED (9.6): a commenter got a notification about A''s post'; end if;
  select count(*) into n from public.get_notifications() g where g.type = 'friend_accepted' and g.actor_id = a;
  if n <> 1 then raise exception 'ANON TEST FAILED: friend accepted notification missing'; end if;
  begin
    perform * from public.notifications;
    raise exception 'ANON TEST FAILED: notifications readable directly';
  exception when insufficient_privilege then null;
  end;
  begin
    perform * from public.device_tokens;
    raise exception 'ANON TEST FAILED: device_tokens readable directly';
  exception when insufficient_privilege then null;
  end;
  perform public.register_device_token('test-token-for-b-0123456789');
  perform public.remove_device_token('test-token-for-b-0123456789');
  passed := passed + 1;

  execute 'reset role';
  perform set_config('request.jwt.claims',
    json_build_object('sub', c, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  select count(*) into n from public.get_notifications() g where g.ref_id in (anon_post, open_post);
  if n <> 0 then raise exception 'ANON TEST FAILED (9.6): a stranger got a notification about A''s post'; end if;
  passed := passed + 1;

  -- ---------- ban A: A's posts disappear, A cannot comment ----------
  execute 'reset role';
  update public.profiles set is_banned = true where id = a;
  perform set_config('request.jwt.claims',
    json_build_object('sub', d, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  select count(*) into n from public.get_post(open_post);
  if n <> 0 then raise exception 'ANON TEST FAILED: banned user''s post still visible'; end if;
  select count(*) into n from public.get_nearby_posts(10.7769, 106.7009, 1000) g where g.id = open_post;
  if n <> 0 then raise exception 'ANON TEST FAILED: banned user''s post still in get_nearby_posts'; end if;
  passed := passed + 1;

  execute 'reset role';
  perform set_config('request.jwt.claims',
    json_build_object('sub', a, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  ok := false;
  begin
    perform public.add_comment(open_post, 'banned comment');
  exception when others then
    ok := sqlerrm = 'account_banned';
  end;
  if not ok then raise exception 'ANON TEST FAILED: banned user can still comment'; end if;
  if public.am_i_banned() is not true then
    raise exception 'ANON TEST FAILED: am_i_banned does not report the ban';
  end if;
  passed := passed + 1;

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
  begin
    perform * from public.get_comments(anon_post);
    raise exception 'ANON TEST FAILED: anon role can call get_comments';
  exception when insufficient_privilege then
    passed := passed + 1;
  end;
  execute 'reset role';

  -- 9.4: no Realtime on posts/comments
  select count(*) into n from pg_publication_tables
   where pubname = 'supabase_realtime' and schemaname = 'public'
     and tablename in ('posts', 'comments', 'likes');
  if n <> 0 then raise exception 'ANON TEST FAILED (9.4): Realtime enabled on posts/comments/likes'; end if;
  passed := passed + 1;
  select count(*) into n from pg_publication_tables
   where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'messages';
  if n <> 1 then raise exception 'ANON TEST FAILED (9.4): Realtime not enabled on messages'; end if;
  passed := passed + 1;

  raise exception 'ALL ANONYMITY TESTS PASSED (% checks). All test data rolled back.', passed;
end
$$;
