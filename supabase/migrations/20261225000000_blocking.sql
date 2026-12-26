-- Blocking. It ends the friendship and hides two people from each other.
-- The blocked person is never told: to them it looks like the other person isn't there.

create table public.blocks (
  blocker_id uuid not null references public.profiles on delete cascade,
  blocked_id uuid not null references public.profiles on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);
create index on public.blocks (blocked_id);

alter table public.blocks enable row level security;
revoke all on public.blocks from anon, authenticated;

-- Blocks are created only by block_person(), which also ends the friendship.
grant select, delete on public.blocks to authenticated;
create policy "Only you see who you blocked" on public.blocks for select to authenticated
  using (blocker_id = (select auth.uid()));
create policy "Unblock" on public.blocks for delete to authenticated
  using (blocker_id = (select auth.uid()));

------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------

create function private.has_blocked_me(person uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.blocks where blocker_id = person and blocked_id = (select auth.uid()));
$$;

create function private.is_blocked_by_me(person uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.blocks where blocker_id = (select auth.uid()) and blocked_id = person);
$$;

-- Whether to show what this person did on a recommendation you can see. You still see people you
-- blocked on your own recommendations, because your friends can see them there and you can delete it.
create function private.can_see_activity(rec uuid, person uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.can_see(rec) and not private.has_blocked_me(person)
    and (not private.is_blocked_by_me(person) or private.is_author(rec));
$$;

grant execute on function private.has_blocked_me, private.is_blocked_by_me, private.can_see_activity to authenticated;

-- One change at a time per pair, so a block and an accepted request can't both go through.
create function private.lock_pair(person uuid) returns void
language sql security definer set search_path = '' as $$
  select pg_advisory_xact_lock(hashtextextended(
    least(auth.uid(), person)::text || greatest(auth.uid(), person)::text, 0));
$$;

------------------------------------------------------------------------------
-- Comments and reactions
------------------------------------------------------------------------------

drop policy "See reactions on what you can see" on public.reactions;
create policy "See reactions on what you can see" on public.reactions for select to authenticated
  using (private.can_see_activity(rec_id, person_id));

drop policy "See comments on what you can see" on public.comments;
create policy "See comments on what you can see" on public.comments for select to authenticated
  using (private.can_see_activity(rec_id, author_id));

------------------------------------------------------------------------------
-- Functions the site calls
------------------------------------------------------------------------------

create function public.block_person(person uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null or person is null or person = me then raise exception 'You can''t block this person.'; end if;
  perform private.lock_pair(person);
  delete from public.friendships where a = least(me, person) and b = greatest(me, person);
  delete from public.friend_requests where (from_id = me and to_id = person) or (from_id = person and to_id = me);
  insert into public.blocks (blocker_id, blocked_id) values (me, person) on conflict do nothing;
end;
$$;
revoke execute on function public.block_person from public, anon;
grant execute on function public.block_person to authenticated;

-- The rest are the same as before, except where they mention blocking or lock_pair.

create or replace function public.people(ids uuid[]) returns setof public.profiles
language sql stable security definer set search_path = '' as $$
  select * from public.profiles where id = any (ids[1:1000]) and not private.has_blocked_me(id);
$$;

create or replace function public.search_people(query text) returns setof public.profiles
language sql stable security definer set search_path = '' as $$
  with q as (
    select regexp_replace(lower(ltrim(btrim(query), '@')), '([\\%_])', '\\\1', 'g') as term
  )
  select p.* from public.profiles p, q
  where char_length(q.term) >= 2
    and p.id <> (select auth.uid())
    and not private.is_friend(p.id)
    and not private.has_blocked_me(p.id)
    and not private.is_blocked_by_me(p.id)
    and (p.username like q.term || '%' or lower(p.name) like '%' || q.term || '%')
  order by p.name, p.username
  limit 20;
$$;

-- People on either side of a block are left out of other people's lists too, so the count matches.
create or replace function public.friend_ids(person uuid) returns uuid[]
language sql stable security definer set search_path = '' as $$
  select (
    select coalesce(array_agg(other), '{}')
    from public.friendships f, lateral (select case when f.a = p.id then f.b else f.a end as other) o
    where p.id in (f.a, f.b) and not private.has_blocked_me(other) and not private.is_blocked_by_me(other)
  )
  from public.profiles p
  where p.id = person and (p.shows_friends or p.id = (select auth.uid()))
    and not private.has_blocked_me(p.id) and not private.is_blocked_by_me(p.id);
$$;

create or replace function public.request_friend(person uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null or person = me then raise exception 'You can''t add this person.'; end if;
  if private.is_friend(person) then return; end if;
  perform private.lock_pair(person);
  if private.has_blocked_me(person) or private.is_blocked_by_me(person) then
    raise exception 'You can''t add this person.';
  end if;
  if exists (select 1 from public.friend_requests where from_id = person and to_id = me) then
    delete from public.friend_requests where (from_id = person and to_id = me) or (from_id = me and to_id = person);
    insert into public.friendships values (least(me, person), greatest(me, person)) on conflict do nothing;
  else
    insert into public.friend_requests (from_id, to_id) values (me, person) on conflict do nothing;
  end if;
end;
$$;

create or replace function public.accept_friend(person uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  perform private.lock_pair(person);
  delete from public.friend_requests where from_id = person and to_id = me;
  if not found then raise exception 'That request is no longer there.'; end if;
  delete from public.friend_requests where from_id = me and to_id = person;
  insert into public.friendships values (least(me, person), greatest(me, person)) on conflict do nothing;
end;
$$;
