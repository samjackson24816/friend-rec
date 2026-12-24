-- Friend Rec: tables, privacy rules and the few functions the site calls.
-- Nothing is reachable unless it is granted here. Signed-out visitors can't read anything.

create schema private;
grant usage on schema private to authenticated;
alter default privileges revoke execute on functions from public;

------------------------------------------------------------------------------
-- Tables
------------------------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  name text not null check (name = btrim(name) and char_length(name) between 1 and 50),
  username text not null unique check (username ~ '^[a-z0-9._]{3,20}$'),
  photo_path text check (photo_path ~ ('^' || id::text || '/[a-z0-9-]+\.jpg$')),
  shows_friends boolean not null default true
);

-- One row per pair, smaller id first, so a friendship can't exist in only one direction.
create table public.friendships (
  a uuid not null references public.profiles on delete cascade,
  b uuid not null references public.profiles on delete cascade,
  primary key (a, b),
  check (a < b)
);
create index on public.friendships (b);

create table public.friend_requests (
  from_id uuid not null references public.profiles on delete cascade,
  to_id uuid not null references public.profiles on delete cascade,
  created_at timestamptz not null default now(),
  primary key (from_id, to_id),
  check (from_id <> to_id)
);
create index on public.friend_requests (to_id);

create table public.recommendations (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles on delete cascade,
  type text not null check (type in
    ('article', 'video', 'podcast', 'movie', 'show', 'book', 'music', 'game', 'other')),
  -- Only web addresses. This also keeps out "javascript:" links.
  url text check (url ~* '^https?://[^\s]+$' and char_length(url) <= 2000),
  title text not null check (title = btrim(title) and char_length(title) between 1 and 300),
  note text not null check (note = btrim(note) and char_length(note) between 1 and 5000),
  all_friends boolean not null,
  created_at timestamptz not null default now()
);
create index on public.recommendations (author_id, created_at desc);

create table public.recommendation_recipients (
  rec_id uuid not null references public.recommendations on delete cascade,
  person_id uuid not null references public.profiles on delete cascade,
  primary key (rec_id, person_id)
);
create index on public.recommendation_recipients (person_id);

create table public.reactions (
  rec_id uuid not null references public.recommendations on delete cascade,
  person_id uuid not null default auth.uid() references public.profiles on delete cascade,
  kind text not null check (kind in ('eyes', 'heart')),
  primary key (rec_id, person_id, kind)
);
create index on public.reactions (person_id);

create table public.comments (
  id uuid primary key default gen_random_uuid(),
  rec_id uuid not null references public.recommendations on delete cascade,
  author_id uuid not null default auth.uid() references public.profiles on delete cascade,
  body text not null check (body = btrim(body) and char_length(body) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index on public.comments (rec_id, created_at);
create index on public.comments (author_id);

create table public.archives (
  rec_id uuid not null references public.recommendations on delete cascade,
  person_id uuid not null default auth.uid() references public.profiles on delete cascade,
  primary key (rec_id, person_id)
);
create index on public.archives (person_id);

------------------------------------------------------------------------------
-- Helpers for the rules. They skip row-level security, so they live in a schema
-- the API doesn't expose and only ever answer about the signed-in person.
------------------------------------------------------------------------------

create function private.is_friend(person uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.friendships
    where a = least(person, (select auth.uid())) and b = greatest(person, (select auth.uid()))
  );
$$;

-- The one visibility rule. Friendship is checked now, not when it was posted, so new friends
-- see older posts and removed friends stop seeing everything.
create function private.can_see(rec uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.recommendations r
    where r.id = rec and (
      r.author_id = (select auth.uid())
      or (private.is_friend(r.author_id) and (r.all_friends or exists (
        select 1 from public.recommendation_recipients
        where rec_id = r.id and person_id = (select auth.uid())
      )))
    )
  );
$$;

create function private.is_author(rec uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.recommendations where id = rec and author_id = (select auth.uid()));
$$;

grant execute on all functions in schema private to authenticated;

------------------------------------------------------------------------------
-- Who can read and change what
------------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.friendships enable row level security;
alter table public.friend_requests enable row level security;
alter table public.recommendations enable row level security;
alter table public.recommendation_recipients enable row level security;
alter table public.reactions enable row level security;
alter table public.comments enable row level security;
alter table public.archives enable row level security;

revoke all on all tables in schema public from anon, authenticated;

-- Your own profile only. Other people's come from people() and search_people(),
-- so nobody can download a list of everyone.
grant select, update (name, username, photo_path, shows_friends) on public.profiles to authenticated;
create policy "Read your own profile" on public.profiles for select to authenticated
  using (id = (select auth.uid()));
create policy "Change your own profile" on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- Friendships are created only by accepting a request.
grant select, delete on public.friendships to authenticated;
create policy "See your own friendships" on public.friendships for select to authenticated
  using ((select auth.uid()) in (a, b));
create policy "End your own friendships" on public.friendships for delete to authenticated
  using ((select auth.uid()) in (a, b));

grant select, delete on public.friend_requests to authenticated;
create policy "See requests to or from you" on public.friend_requests for select to authenticated
  using ((select auth.uid()) in (from_id, to_id));
create policy "Cancel or decline a request" on public.friend_requests for delete to authenticated
  using ((select auth.uid()) in (from_id, to_id));

-- Created and edited through save_recommendation(), which keeps the audience in step.
grant select, delete on public.recommendations to authenticated;
create policy "See your own and what friends share with you" on public.recommendations for select to authenticated
  using (author_id = (select auth.uid()) or private.can_see(id));
create policy "Delete your own" on public.recommendations for delete to authenticated
  using (author_id = (select auth.uid()));

grant select on public.recommendation_recipients to authenticated;
create policy "Only the author sees who was chosen" on public.recommendation_recipients for select to authenticated
  using (private.is_author(rec_id));

grant select, insert (rec_id, kind), delete on public.reactions to authenticated;
create policy "See reactions on what you can see" on public.reactions for select to authenticated
  using (private.can_see(rec_id));
create policy "React to other people's" on public.reactions for insert to authenticated
  with check (person_id = (select auth.uid()) and private.can_see(rec_id) and not private.is_author(rec_id));
create policy "Take back your own reaction" on public.reactions for delete to authenticated
  using (person_id = (select auth.uid()));

grant select, insert (rec_id, body), delete on public.comments to authenticated;
create policy "See comments on what you can see" on public.comments for select to authenticated
  using (private.can_see(rec_id));
create policy "Comment on what you can see" on public.comments for insert to authenticated
  with check (author_id = (select auth.uid()) and private.can_see(rec_id));
create policy "Delete your own, or any on your recommendation" on public.comments for delete to authenticated
  using (author_id = (select auth.uid()) or private.is_author(rec_id));

grant select, insert (rec_id), delete on public.archives to authenticated;
create policy "Only you see what you archived" on public.archives for select to authenticated
  using (person_id = (select auth.uid()));
create policy "Archive other people's" on public.archives for insert to authenticated
  with check (person_id = (select auth.uid()) and private.can_see(rec_id) and not private.is_author(rec_id));
create policy "Unarchive" on public.archives for delete to authenticated
  using (person_id = (select auth.uid()));

------------------------------------------------------------------------------
-- Functions the site calls
------------------------------------------------------------------------------

-- Names and photos for people whose ids you already have, from a friend list or a comment.
create function public.people(ids uuid[]) returns setof public.profiles
language sql stable security definer set search_path = '' as $$
  select * from public.profiles where id = any (ids[1:1000]);
$$;

-- People who aren't your friends yet, by name or the start of a username.
create function public.search_people(query text) returns setof public.profiles
language sql stable security definer set search_path = '' as $$
  with q as (
    select regexp_replace(lower(ltrim(btrim(query), '@')), '([\\%_])', '\\\1', 'g') as term
  )
  select p.* from public.profiles p, q
  where char_length(q.term) >= 2
    and p.id <> (select auth.uid())
    and not private.is_friend(p.id)
    and (p.username like q.term || '%' or lower(p.name) like '%' || q.term || '%')
  order by p.name, p.username
  limit 20;
$$;

-- Null when the list is private. Counts come from this too, so they are hidden along with it.
create function public.friend_ids(person uuid) returns uuid[]
language sql stable security definer set search_path = '' as $$
  select (
    select coalesce(array_agg(case when f.a = p.id then f.b else f.a end), '{}')
    from public.friendships f where p.id in (f.a, f.b)
  )
  from public.profiles p
  where p.id = person and (p.shows_friends or p.id = (select auth.uid()));
$$;

-- Asks to be friends. If they already asked you, this accepts.
create function public.request_friend(person uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null or person = me then raise exception 'You can''t add this person.'; end if;
  if private.is_friend(person) then return; end if;
  -- One at a time per pair, in case both people tap Add at once.
  perform pg_advisory_xact_lock(hashtextextended(least(me, person)::text || greatest(me, person)::text, 0));
  if exists (select 1 from public.friend_requests where from_id = person and to_id = me) then
    delete from public.friend_requests where (from_id = person and to_id = me) or (from_id = me and to_id = person);
    insert into public.friendships values (least(me, person), greatest(me, person)) on conflict do nothing;
  else
    insert into public.friend_requests (from_id, to_id) values (me, person) on conflict do nothing;
  end if;
end;
$$;

-- Accepting is separate from asking, so accepting a request that was just cancelled doesn't send a new one.
create function public.accept_friend(person uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  delete from public.friend_requests where from_id = person and to_id = me;
  if not found then raise exception 'That request is no longer there.'; end if;
  delete from public.friend_requests where from_id = me and to_id = person;
  insert into public.friendships values (least(me, person), greatest(me, person)) on conflict do nothing;
end;
$$;

-- Posts a new recommendation, or edits one of yours when rec is given.
-- Editing keeps the date, comments and reactions.
create function public.save_recommendation(
  rec uuid, type text, url text, title text, note text, all_friends boolean, recipients uuid[]
) returns uuid
language plpgsql security definer set search_path = '' as $$
#variable_conflict use_column
declare
  me uuid := auth.uid();
  saved uuid;
  chosen uuid[];
begin
  if me is null then raise exception 'Sign in first.'; end if;
  if not save_recommendation.all_friends then
    select array_agg(distinct person) into chosen
    from unnest(save_recommendation.recipients) as person where private.is_friend(person);
    if chosen is null then raise exception 'Choose at least one friend.'; end if;
  end if;

  if save_recommendation.rec is null then
    insert into public.recommendations (author_id, type, url, title, note, all_friends)
    values (me, save_recommendation.type, save_recommendation.url, btrim(save_recommendation.title),
            btrim(save_recommendation.note), save_recommendation.all_friends)
    returning id into saved;
  else
    update public.recommendations r
    set type = save_recommendation.type, url = save_recommendation.url, title = btrim(save_recommendation.title),
        note = btrim(save_recommendation.note), all_friends = save_recommendation.all_friends
    where r.id = save_recommendation.rec and r.author_id = me
    returning r.id into saved;
    if saved is null then raise exception 'You can only edit your own recommendations.'; end if;
    delete from public.recommendation_recipients where rec_id = saved;
  end if;

  if chosen is not null then
    insert into public.recommendation_recipients (rec_id, person_id) select saved, unnest(chosen);
  end if;
  return saved;
end;
$$;

revoke execute on all functions in schema public from public, anon;
grant execute on all functions in schema public to authenticated;

------------------------------------------------------------------------------
-- A profile for every new account
------------------------------------------------------------------------------

-- Uses the name from Google and makes up a username from it. Both can be changed on Profile.
-- The email address is never used, since other people see these.
create function private.create_profile() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  full_name text := left(btrim(coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', '')), 50);
  base text := left(regexp_replace(lower(full_name), '[^a-z0-9]', '', 'g'), 14);
begin
  full_name := btrim(full_name);
  if full_name = '' then full_name := 'New Friend'; end if;
  if base = '' then base := 'friend'; end if;
  loop
    begin
      insert into public.profiles (id, name, username)
      values (new.id, full_name, base || (10000 + floor(random() * 90000))::int);
      return new;
    exception when unique_violation then
      -- That username is taken: try another number.
    end;
  end loop;
end;
$$;
revoke execute on function private.create_profile() from public, authenticated;

create trigger create_profile after insert on auth.users
  for each row execute function private.create_profile();

------------------------------------------------------------------------------
-- Profile photos: small JPEGs, each in a folder named after its owner
------------------------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('photos', 'photos', true, 204800, '{image/jpeg}');

create policy "See your own photo files" on storage.objects for select to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "Add your own photo" on storage.objects for insert to authenticated
  with check (bucket_id = 'photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "Delete your own photo" on storage.objects for delete to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
