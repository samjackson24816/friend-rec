-- Made-up accounts for local testing, the same people as in the iOS app.
-- Only used on this computer. Never run this against the real project.
-- Emails are <username>@example.test and every password is "local-test-only".
-- New Person hasn't picked a username yet.

create function pg_temp.id(n int) returns uuid language sql immutable as
  $$ select ('00000000-0000-4000-8000-00000000000' || n)::uuid $$;

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change, email_change_token_new)
select '00000000-0000-0000-0000-000000000000', pg_temp.id(n), 'authenticated', 'authenticated',
  username || '@example.test', extensions.crypt('local-test-only', extensions.gen_salt('bf')), now(),
  '{"provider":"email","providers":["email"]}', jsonb_build_object('full_name', name, 'chose_username', username <> 'new'), now(), now(), '', '', '', ''
from (values (1, 'sam', 'Sam Test'), (2, 'maya', 'Maya Torres'), (3, 'leop', 'Leo Park'),
  (4, 'priyan', 'Priya Nair'), (5, 'jonah', 'Jonah Reed'), (6, 'elisem', 'Elise Martin'),
  (7, 'new', 'New Person')) v(n, username, name);

insert into auth.identities (id, user_id, provider_id, provider, identity_data, created_at, updated_at, last_sign_in_at)
select gen_random_uuid(), id, id::text, 'email', jsonb_build_object('sub', id::text, 'email', email), now(), now(), now()
from auth.users;

update public.profiles p set username = split_part(u.email, '@', 1) from auth.users u where u.id = p.id and u.email <> 'new@example.test';
-- Leo and Elise keep their friend lists private.
update public.profiles set shows_friends = false where username in ('leop', 'elisem');

insert into public.friendships values
  (pg_temp.id(1), pg_temp.id(2)), (pg_temp.id(1), pg_temp.id(3)), (pg_temp.id(1), pg_temp.id(4)),
  (pg_temp.id(2), pg_temp.id(3)), (pg_temp.id(2), pg_temp.id(5)), (pg_temp.id(4), pg_temp.id(5));
insert into public.friend_requests (from_id, to_id) values (pg_temp.id(5), pg_temp.id(1));

insert into public.recommendations (id, author_id, type, url, title, note, all_friends, created_at) values
  (pg_temp.id(1), pg_temp.id(2), 'movie', null, 'Spirited Away',
   'Rewatched it last night and the train scene still gets me. Watch it on the biggest screen you can.',
   true, now() - interval '2 hours'),
  (pg_temp.id(2), pg_temp.id(3), 'book', 'https://en.wikipedia.org/wiki/Project_Hail_Mary', 'Project Hail Mary',
   'You like problem-solving stories, and this is one long, funny one. Go in without reading the blurb.',
   false, now() - interval '9 hours'),
  (pg_temp.id(3), pg_temp.id(4), 'podcast', 'https://99percentinvisible.org', '99% Invisible',
   E'Great for walks. Every episode makes me notice something I''d been ignoring, like curb cuts, revolving doors or the little flags cities design for themselves.\n\nStart anywhere, the episodes stand alone. If you only try one, pick a topic you''re sure is boring. Those are always the ones I end up telling people about at dinner.\n\nThe host''s voice is also very calming, so it works for falling asleep too. I mean that as a compliment.',
   true, now() - interval '30 hours'),
  (pg_temp.id(4), pg_temp.id(5), 'game', 'https://en.wikipedia.org/wiki/Outer_Wilds', 'Outer Wilds',
   'The best sense of discovery I''ve had in a game. Don''t look anything up.', true, now() - interval '3 days'),
  (pg_temp.id(5), pg_temp.id(6), 'music', 'https://en.wikipedia.org/wiki/In_Rainbows', 'In Rainbows',
   'Headphones on, start to finish.', true, now() - interval '4 days'),
  (pg_temp.id(6), pg_temp.id(1), 'show', 'https://en.wikipedia.org/wiki/The_Bear_(TV_series)', 'The Bear',
   'Stressful in the best way. Stick with it through episode seven.', true, now() - interval '50 hours');

insert into public.recommendation_recipients values (pg_temp.id(2), pg_temp.id(1));
insert into public.reactions values
  (pg_temp.id(1), pg_temp.id(3), 'eyes'), (pg_temp.id(6), pg_temp.id(2), 'eyes'), (pg_temp.id(6), pg_temp.id(4), 'eyes');
insert into public.comments (rec_id, author_id, body, created_at) values
  (pg_temp.id(1), pg_temp.id(3), 'The soot sprites are the best part.', now() - interval '1 hour'),
  (pg_temp.id(6), pg_temp.id(2), 'Episode seven! I had to take a walk after.', now() - interval '20 hours');

-- Where the local database finds the function that sends notifications.
select vault.create_secret('http://kong:8000/functions/v1/send-notifications', 'push_url');
