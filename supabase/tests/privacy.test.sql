-- The privacy rules, checked as each test person. Uses the people in seed.sql and undoes its changes.
begin;
create extension if not exists pgtap with schema extensions;
select no_plan();

create function pg_temp.id(n int) returns uuid language sql immutable as
  $$ select ('00000000-0000-4000-8000-00000000000' || n)::uuid $$;
create function pg_temp.become(n int) returns void language plpgsql as $$ begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', json_build_object('sub', pg_temp.id(n), 'role', 'authenticated')::text, true);
end $$;
create function pg_temp.titles() returns text language sql as
  $$ select coalesce(string_agg(title, ', ' order by title), '') from public.recommendations $$;
grant execute on function pg_temp.id, pg_temp.become, pg_temp.titles to anon, authenticated;
-- 1 Sam, 2 Maya, 3 Leo (private list), 4 Priya, 5 Jonah, 6 Elise

-- Signed out
set local role anon;
select throws_ok('select * from public.profiles', '42501', null, 'signed out: no profiles');
select throws_ok('select * from public.recommendations', '42501', null, 'signed out: no recommendations');
select throws_ok('select * from public.comments', '42501', null, 'signed out: no comments');
select throws_ok($$ select * from public.search_people('maya') $$, '42501', null, 'signed out: no search');
select throws_ok('select public.friend_ids(null)', '42501', null, 'signed out: no friend lists');
select throws_ok('select * from public.people(null)', '42501', null, 'signed out: no people');

-- Seeing recommendations
select pg_temp.become(1);
select is(pg_temp.titles(), '99% Invisible, Project Hail Mary, Spirited Away, The Bear', 'Sam sees own and friends'' only');
select pg_temp.become(2);
select is(pg_temp.titles(), 'Outer Wilds, Spirited Away, The Bear', 'Maya does not see Leo''s limited one');
select is((select count(*)::int from public.recommendation_recipients), 0, 'Maya learns no recipients');
select pg_temp.become(5);
select is(pg_temp.titles(), '99% Invisible, Outer Wilds, Spirited Away', 'Jonah does not see Sam''s');
select is((select count(*)::int from public.comments where rec_id = pg_temp.id(6)), 0, 'nor comments on it');
select is((select count(*)::int from public.reactions where rec_id = pg_temp.id(6)), 0, 'nor reactions to it');
select throws_ok($$ insert into public.comments (rec_id, body) values (pg_temp.id(6), 'hi') $$, '42501', null, 'nor can he comment');
select throws_ok($$ insert into public.reactions (rec_id, kind) values (pg_temp.id(6), 'eyes') $$, '42501', null, 'nor react');
select throws_ok($$ insert into public.archives (rec_id) values (pg_temp.id(6)) $$, '42501', null, 'nor archive');
select pg_temp.become(3);
select is((select count(*)::int from public.recommendation_recipients), 1, 'the author sees who was chosen');
select pg_temp.become(1);
select is((select count(*)::int from public.recommendation_recipients), 0, 'a recipient does not');

-- Changing recommendations
select throws_ok($$ insert into public.recommendations (author_id, type, title, note, all_friends)
  values (pg_temp.id(2), 'movie', 'x', 'x', true) $$, '42501', null, 'no posting directly, or as someone else');
select throws_ok($$ update public.recommendations set title = 'x' $$, '42501', null, 'no direct edits');
select throws_ok($$ select public.save_recommendation(pg_temp.id(1), 'movie', null, 'x', 'x', true, '{}') $$,
  'P0001', null, 'no editing someone else''s');
delete from public.recommendations where id = pg_temp.id(1);
select is((select count(*)::int from public.recommendations where id = pg_temp.id(1)), 1, 'no deleting someone else''s');
select throws_ok($$ select public.save_recommendation(null, 'article', 'javascript:alert(1)', 'x', 'x', true, '{}') $$,
  '23514', null, 'web links only');
select throws_ok($$ select public.save_recommendation(null, 'movie', null, 'x', 'x', false, array[pg_temp.id(6)]) $$,
  'P0001', null, 'no sharing with only a stranger');

select lives_ok($$ select public.save_recommendation(pg_temp.id(6), 'show', null, 'The Bear', 'New note', false,
  array[pg_temp.id(4), pg_temp.id(6)]) $$, 'Sam limits The Bear to Priya');
select is((select array_agg(person_id) from public.recommendation_recipients), array[pg_temp.id(4)], 'the stranger is left out');
select is((select count(*)::int from public.comments where rec_id = pg_temp.id(6)), 1, 'its comments are kept');
select ok((select created_at < now() - interval '49 hours' from public.recommendations where id = pg_temp.id(6)), 'and its date');
select pg_temp.become(2);
select is(pg_temp.titles(), 'Outer Wilds, Spirited Away', 'Maya can''t see it now');
select is((select count(*)::int from public.comments where rec_id = pg_temp.id(6)), 0, 'nor her own comment there');
select pg_temp.become(4);
select is(pg_temp.titles(), '99% Invisible, Outer Wilds, The Bear', 'Priya still can');

-- Reactions, comments and archives
select pg_temp.become(1);
select lives_ok($$ insert into public.reactions (rec_id, kind) values (pg_temp.id(1), 'eyes'), (pg_temp.id(1), 'heart') $$, 'both reactions');
select throws_ok($$ insert into public.reactions (rec_id, kind) values (pg_temp.id(6), 'eyes') $$, '42501', null, 'not on your own');
select throws_ok($$ insert into public.reactions (rec_id, person_id, kind) values (pg_temp.id(1), pg_temp.id(2), 'heart') $$, '42501', null, 'not as someone else');
delete from public.reactions where rec_id = pg_temp.id(1);
select is((select array_agg(person_id) from public.reactions where rec_id = pg_temp.id(1)), array[pg_temp.id(3)], 'you take back only your own');
select throws_ok($$ insert into public.comments (rec_id, body, author_id) values (pg_temp.id(1), 'x', pg_temp.id(2)) $$, '42501', null, 'no commenting as someone else');
select throws_ok($$ insert into public.comments (rec_id, body) values (pg_temp.id(1), '  ') $$, '23514', null, 'no blank comments');
select throws_ok($$ update public.comments set body = 'x' $$, '42501', null, 'no editing comments');
delete from public.comments where rec_id = pg_temp.id(1);
select is((select count(*)::int from public.comments where rec_id = pg_temp.id(1)), 1, 'no deleting Leo''s comment on Maya''s');
insert into public.comments (rec_id, body) values (pg_temp.id(1), 'From Sam');
delete from public.comments where body = 'From Sam';
select is((select count(*)::int from public.comments where body = 'From Sam'), 0, 'you can delete your own');
delete from public.comments where rec_id = pg_temp.id(6);
select is((select count(*)::int from public.comments where rec_id = pg_temp.id(6)), 0, 'and any on your recommendation');
select lives_ok($$ insert into public.archives (rec_id) values (pg_temp.id(1)) $$, 'archive a friend''s');
select throws_ok($$ insert into public.archives (rec_id) values (pg_temp.id(6)) $$, '42501', null, 'not your own');
select pg_temp.become(2);
select is((select count(*)::int from public.archives), 0, 'nobody else can tell');

-- Friend lists and finding people
select is(public.friend_ids(pg_temp.id(3)), null, 'Leo''s list is private');
select ok(pg_temp.id(3) = any (public.friend_ids(pg_temp.id(1))), 'but he is on Sam''s');
select is(cardinality(public.friend_ids(pg_temp.id(5))), 2, 'Jonah''s is public');
select is((select count(*)::int from public.friendships where pg_temp.id(2) not in (a, b)), 0, 'no reading others'' friendships directly');
select is((select count(*)::int from public.profiles), 1, 'no listing everyone');
select is((select count(*)::int from public.search_people('e')), 0, 'search needs two letters');
select is((select count(*)::int from public.search_people('%%')), 0, 'and has no wildcards');
select is((select string_agg(name, ',') from public.search_people('@ELISE')), 'Elise Martin', 'finds by username');
select is((select count(*)::int from public.search_people('jonah')), 0, 'leaves out friends');
select pg_temp.become(3);
select is(cardinality(public.friend_ids(pg_temp.id(3))), 2, 'Leo sees his own list');

-- Becoming friends
select pg_temp.become(1);
select throws_ok($$ insert into public.friendships values (pg_temp.id(1), pg_temp.id(6)) $$, '42501', null, 'no friending without asking');
select throws_ok($$ select public.accept_friend(pg_temp.id(6)) $$, 'P0001', null, 'no accepting a request that wasn''t sent');
select public.request_friend(pg_temp.id(6));
select throws_ok($$ select public.accept_friend(pg_temp.id(6)) $$, 'P0001', null, 'no accepting your own');
select is((select count(*)::int from public.recommendations where author_id = pg_temp.id(6)), 0, 'asking shows you nothing');
select pg_temp.become(2);
select is((select count(*)::int from public.friend_requests), 0, 'others can''t see the request');
select pg_temp.become(6);
select public.accept_friend(pg_temp.id(1));
select is((select count(*)::int from public.friend_requests), 0, 'accepting clears it');
select pg_temp.become(1);
select is((select count(*)::int from public.recommendations where author_id = pg_temp.id(6)), 1, 'new friends see older posts');
select public.request_friend(pg_temp.id(5));
select ok(pg_temp.id(5) = any (public.friend_ids(pg_temp.id(1))), 'asking someone who asked you accepts');
delete from public.friendships where a = pg_temp.id(1) and b = pg_temp.id(2);
select is((select count(*)::int from public.recommendations where author_id = pg_temp.id(2)), 0, 'removing hides theirs');
select pg_temp.become(2);
select is((select count(*)::int from public.recommendations where author_id = pg_temp.id(1)), 0, 'and yours from them');

-- Blocking. Leo is friends with Sam and Maya, commented on Maya's Spirited Away, and has a private list.
reset role;
insert into public.friendships values (pg_temp.id(1), pg_temp.id(2)) on conflict do nothing;
insert into public.reactions values (pg_temp.id(6), pg_temp.id(3), 'eyes');
insert into public.comments (rec_id, author_id, body) values
  (pg_temp.id(6), pg_temp.id(3), 'Leo on Sam''s'), (pg_temp.id(1), pg_temp.id(1), 'Sam on Maya''s'), (pg_temp.id(2), pg_temp.id(1), 'Sam on Leo''s');
update public.recommendations set all_friends = true where id = pg_temp.id(6);
set local role anon;
select throws_ok('select * from public.blocks', '42501', null, 'signed out: no blocks');
select throws_ok('select public.block_person(null)', '42501', null, 'signed out: no blocking');
select pg_temp.become(1);
select throws_ok($$ insert into public.blocks (blocker_id, blocked_id) values (pg_temp.id(1), pg_temp.id(3)) $$, '42501', null, 'no blocking directly');
select throws_ok($$ select public.block_person(pg_temp.id(1)) $$, 'P0001', null, 'no blocking yourself');
select lives_ok($$ select public.block_person(pg_temp.id(3)) $$, 'Sam blocks Leo');
select lives_ok($$ select public.block_person(pg_temp.id(3)) $$, 'twice is fine');
select ok(not pg_temp.id(3) = any (public.friend_ids(pg_temp.id(1))), 'which ends the friendship');
select is((select count(*)::int from public.recommendations where author_id = pg_temp.id(3)), 0, 'and hides Leo''s recommendations');
select is((select count(*)::int from public.comments where rec_id = pg_temp.id(1) and author_id = pg_temp.id(3)), 0, 'Leo''s comments on Maya''s are hidden');
select is((select count(*)::int from public.reactions where rec_id = pg_temp.id(1) and person_id = pg_temp.id(3)), 0, 'and his reactions');
select is((select count(*)::int from public.comments where rec_id = pg_temp.id(6) and author_id = pg_temp.id(3)), 1, 'but not on Sam''s own');
select is((select count(*)::int from public.reactions where rec_id = pg_temp.id(6) and person_id = pg_temp.id(3)), 1, 'nor his reactions there');
delete from public.comments where rec_id = pg_temp.id(6) and author_id = pg_temp.id(3);
select is((select count(*)::int from public.comments where rec_id = pg_temp.id(6) and author_id = pg_temp.id(3)), 0, 'so Sam can delete them');
select is((select count(*)::int from public.search_people('leop')), 0, 'Sam can''t find Leo');
select is((select count(*)::int from public.people(array[pg_temp.id(3)])), 1, 'but has his name, to unblock him');
select ok(not pg_temp.id(3) = any (public.friend_ids(pg_temp.id(2))), 'Leo is left out of Maya''s list');
select throws_ok($$ select public.request_friend(pg_temp.id(3)) $$, 'P0001', null, 'no adding someone you blocked');

select pg_temp.become(3);
select is((select count(*)::int from public.blocks), 0, 'Leo isn''t told');
delete from public.blocks where true;
select is((select count(*)::int from public.recommendations where author_id = pg_temp.id(1)), 0, 'Leo can''t see Sam''s recommendations');
select is((select count(*)::int from public.comments where author_id = pg_temp.id(1)), 0, 'or Sam''s comments, even on Leo''s own');
select is((select count(*)::int from public.people(array[pg_temp.id(1)])), 0, 'or Sam''s profile');
select is((select count(*)::int from public.search_people('sam')), 0, 'or find Sam');
select is(public.friend_ids(pg_temp.id(1)), null, 'or see Sam''s friends');
select ok(not pg_temp.id(1) = any (public.friend_ids(pg_temp.id(2))), 'or see Sam on Maya''s list');
select throws_ok($$ select public.request_friend(pg_temp.id(1)) $$, 'P0001', null, 'or ask to be friends');
select pg_temp.become(2);
select is((select count(*)::int from public.comments where rec_id = pg_temp.id(1)), 2, 'Maya still sees both of them');

select pg_temp.become(1);
select is((select count(*)::int from public.blocks), 1, 'Leo couldn''t unblock himself');
delete from public.blocks where blocked_id = pg_temp.id(3);
select ok(not pg_temp.id(3) = any (public.friend_ids(pg_temp.id(1))), 'unblocking doesn''t bring the friendship back');
select public.request_friend(pg_temp.id(3));
select is((select count(*)::int from public.friend_requests where to_id = pg_temp.id(3)), 1, 'but Sam can ask again');
select pg_temp.become(3);
select public.block_person(pg_temp.id(1));
select is((select count(*)::int from public.friend_requests), 0, 'blocking clears a request');
select throws_ok($$ select public.accept_friend(pg_temp.id(1)) $$, 'P0001', null, 'so it can''t be accepted');

-- Profiles
select pg_temp.become(2);
select throws_ok($$ update public.profiles set username = 'leop' $$, '23505', null, 'usernames are unique');
select throws_ok($$ update public.profiles set username = 'Bad Name' $$, '23514', null, 'and well formed');
select throws_ok($$ update public.profiles set photo_path = pg_temp.id(3) || '/x.jpg' $$, '23514', null, 'no using someone else''s photo');
update public.profiles set name = 'Maya T' where true;
select is((select name from public.people(array[pg_temp.id(3)])), 'Leo Park', 'you change only your own');

-- Deleting your account. Maya has a photo file and Sam doesn't.
reset role;
insert into storage.objects (bucket_id, name) values ('photos', pg_temp.id(2) || '/x.jpg');
insert into public.comments (rec_id, author_id, body) values (pg_temp.id(6), pg_temp.id(2), 'Maya on Sam''s');
set local role anon;
select throws_ok('select public.delete_account()', '42501', null, 'signed out: no deleting accounts');
select pg_temp.become(2);
select throws_ok('select public.delete_account()', 'P0001', null, 'no deleting an account that still has photos');
select pg_temp.become(1);
select lives_ok('select public.delete_account()', 'Sam deletes his account');
reset role;
select is((select count(*)::int from auth.users where id = pg_temp.id(1)), 0, 'his sign-in is gone');
select is((select count(*)::int from auth.identities where user_id = pg_temp.id(1)), 0, 'and the link to Google');
select is((select count(*)::int from public.profiles where id = pg_temp.id(1)), 0, 'and his profile');
select is((select count(*)::int from public.recommendations where author_id = pg_temp.id(1)), 0, 'and his recommendations');
select is((select count(*)::int from public.comments where author_id = pg_temp.id(1) or rec_id = pg_temp.id(6)), 0,
  'and his comments, and everyone''s on his recommendations');
select is((select count(*)::int from public.friendships where pg_temp.id(1) in (a, b)), 0, 'and his friendships');
select is((select count(*)::int from public.profiles where id in (pg_temp.id(2), pg_temp.id(3))), 2, 'other people are untouched');
select is((select count(*)::int from public.recommendations where id = pg_temp.id(1)), 1, 'and so are their recommendations');

-- New accounts
insert into auth.users (id, email, raw_user_meta_data) values
  (gen_random_uuid(), 'secret-name@example.test', '{}'), (gen_random_uuid(), 'b@example.test', '{"full_name":"Zoë Longname-Withmorethanfourteen"}');
select is((select count(*)::int from public.profiles p join auth.users u using (id)
  where u.email = 'secret-name@example.test' and p.name = 'New Friend' and p.username ~ '^friend\d{5}$'), 1, 'no name: nothing taken from the email');
select is((select count(*)::int from public.profiles where name like 'Zoë%' and char_length(username) <= 20), 1, 'long names still get a valid username');

select * from finish();
rollback;
