-- Notifications for the website, even while it's closed. In order:
--   1. A trigger notices something happened and adds a row to the queue for each device to tell.
--   2. It wakes the send-notifications function, which runs separately, so nobody waits for it.
--   3. The function claims rows here, which checks the privacy rules again, and sends them.
-- Anything that fails stays in the queue, and is tried again for a day.

create extension if not exists pg_net with schema extensions;
create extension if not exists pg_cron with schema pg_catalog;

------------------------------------------------------------------------------
-- Tables
------------------------------------------------------------------------------

-- Browsers to notify. A browser belongs to whoever turned notifications on there last.
create table public.push_devices (
  id uuid primary key default gen_random_uuid(),
  person_id uuid not null references public.profiles on delete cascade,
  -- The server sends requests to this address, so only the browser makers' own push services are
  -- allowed: Google, Mozilla, Apple and Microsoft.
  endpoint text not null unique check (char_length(endpoint) <= 2000 and endpoint ~ (
    '^https://(fcm\.googleapis\.com|jmt17\.google\.com|([a-z0-9-]+\.)*push\.services\.mozilla\.com'
    || '|([a-z0-9-]+\.)*push\.apple\.com|([a-z0-9-]+\.)+notify\.windows\.com)/[A-Za-z0-9._~:/?=&%+-]+$')),
  -- The browser's keys. Messages are locked with them, so the push service can't read them.
  p256dh text not null check (p256dh ~ '^[A-Za-z0-9_-]{87}$'),
  auth text not null check (auth ~ '^[A-Za-z0-9_-]{22}$'),
  seen_at timestamptz not null default now()
);
create index on public.push_devices (person_id);

-- Kinds of notification a person turned off, on all their devices. No row means it's on.
create table public.notifications_off (
  person_id uuid not null default auth.uid() references public.profiles on delete cascade,
  kind text not null check (kind in ('request', 'accept', 'comment', 'recommendation')),
  primary key (person_id, kind)
);

-- Rows stay for a day after they're sent, so the same thing can't notify someone twice, such as
-- a friend request that is taken back and sent again.
create table private.notification_queue (
  id uuid primary key default gen_random_uuid(),
  device_id uuid not null references public.push_devices on delete cascade,
  kind text not null,
  -- The person who asked or accepted, the comment, or the recommendation.
  item_id uuid not null,
  created_at timestamptz not null default now(),
  attempts int not null default 0,
  try_at timestamptz not null default now(),
  sent_at timestamptz,
  unique (device_id, kind, item_id)
);
create index on private.notification_queue (try_at) where sent_at is null;

alter table public.push_devices enable row level security;
alter table public.notifications_off enable row level security;
alter table private.notification_queue enable row level security;
revoke all on public.push_devices, public.notifications_off, private.notification_queue from anon, authenticated;

-- Devices are added only by register_push_device(). Nobody can read the keys back.
grant select (person_id, endpoint), delete on public.push_devices to authenticated;
create policy "See your own devices" on public.push_devices for select to authenticated
  using (person_id = (select auth.uid()));
create policy "Remove your own devices" on public.push_devices for delete to authenticated
  using (person_id = (select auth.uid()));

grant select, insert (kind), delete on public.notifications_off to authenticated;
create policy "See your own choices" on public.notifications_off for select to authenticated
  using (person_id = (select auth.uid()));
create policy "Turn a kind off" on public.notifications_off for insert to authenticated
  with check (person_id = (select auth.uid()));
create policy "Turn a kind back on" on public.notifications_off for delete to authenticated
  using (person_id = (select auth.uid()));

------------------------------------------------------------------------------
-- Who can see what, for someone other than the signed-in person. The existing helpers now use
-- these, so there is still only one visibility rule. Only other database functions can call them.
------------------------------------------------------------------------------

create function private.are_friends(one uuid, other uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.friendships where a = least(one, other) and b = greatest(one, other));
$$;

create function private.person_can_see(person uuid, rec uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.recommendations r
    where r.id = rec and (
      r.author_id = person
      or (private.are_friends(person, r.author_id) and (r.all_friends or exists (
        select 1 from public.recommendation_recipients where rec_id = r.id and person_id = person
      )))
    )
  );
$$;

create or replace function private.is_friend(person uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.are_friends(person, (select auth.uid()));
$$;

create or replace function private.can_see(rec uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.person_can_see((select auth.uid()), rec);
$$;

-- What a notification says, or no row if this person shouldn't get it. Checked when something
-- happens and again just before sending, in case it was deleted, hidden or turned off in between.
create function private.notification(person uuid, kind text, item uuid)
returns table (actor uuid, name text, rec uuid, title text, comment text)
language sql stable security definer set search_path = '' as $$
  select p.id, p.name, found.rec, found.title, found.comment
  from (
    select q.from_id as actor, null::uuid as rec, null as title, null as comment
    from public.friend_requests q
    where notification.kind = 'request' and q.from_id = item and q.to_id = person
    union all
    select item, null, null, null
    where notification.kind = 'accept' and private.are_friends(person, item)
    union all
    select c.author_id, r.id, r.title, c.body
    from public.comments c join public.recommendations r on r.id = c.rec_id
    where notification.kind = 'comment' and c.id = item and r.author_id = person
    union all
    select r.author_id, r.id, r.title, null
    from public.recommendations r
    where notification.kind = 'recommendation' and r.id = item and private.person_can_see(person, r.id)
  ) found
  join public.profiles p on p.id = found.actor
  where p.id <> person
    and not exists (select 1 from public.notifications_off o where o.person_id = person and o.kind = notification.kind)
    and not exists (select 1 from public.blocks b
      where (b.blocker_id, b.blocked_id) in ((person, found.actor), (found.actor, person)));
$$;

------------------------------------------------------------------------------
-- Adding to the queue
------------------------------------------------------------------------------

-- Tells the send-notifications function there's something to send. Its address and the secret that
-- proves the call came from here are in the Vault. Until the address is added, nothing is sent.
create function private.wake_sender() returns void
language plpgsql security definer set search_path = '' as $$
declare
  address text := (select decrypted_secret from vault.decrypted_secrets where name = 'push_url');
begin
  if address is null or not exists (
    select 1 from private.notification_queue where sent_at is null and try_at <= now()
  ) then return; end if;
  perform net.http_post(url := address, headers := jsonb_build_object(
    'Content-Type', 'application/json',
    'x-push-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'push_secret')));
exception when others then
  raise warning 'Couldn''t start sending notifications: %', sqlerrm; -- The next minute's try will.
end;
$$;

-- Never throws, so a problem here can't stop someone from posting, commenting or adding a friend.
create function private.queue_notifications(people uuid[], kind text, item uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  insert into private.notification_queue (device_id, kind, item_id)
  select d.id, queue_notifications.kind, item from public.push_devices d
  where d.person_id = any (people)
    and exists (select 1 from private.notification(d.person_id, queue_notifications.kind, item))
  on conflict do nothing;
  if found then perform private.wake_sender(); end if;
exception when others then
  raise warning 'Couldn''t queue notifications: %', sqlerrm;
end;
$$;

create function private.request_added() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform private.queue_notifications(array[new.to_id], 'request', new.from_id);
  return null;
end;
$$;
create trigger notify after insert on public.friend_requests
  for each row execute function private.request_added();

-- Friendships are made only by accepting, whether from accept_friend() or from asking someone who
-- already asked you. Either way the signed-in person accepted, and the other one asked first.
create function private.friendship_added() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me in (new.a, new.b) then
    perform private.queue_notifications(array[case when me = new.a then new.b else new.a end], 'accept', me);
  end if;
  return null;
end;
$$;
create trigger notify after insert on public.friendships
  for each row execute function private.friendship_added();

create function private.comment_added() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform private.queue_notifications(
    array(select author_id from public.recommendations where id = new.rec_id), 'comment', new.id);
  return null;
end;
$$;
create trigger notify after insert on public.comments
  for each row execute function private.comment_added();

create function private.recommendation_added() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform private.queue_notifications(
    array(select case when a = new.author_id then b else a end from public.friendships where new.author_id in (a, b)),
    'recommendation', new.id);
  return null;
end;
$$;
-- Waits until everything is saved, because the chosen people are added after the recommendation.
create constraint trigger notify after insert on public.recommendations
  deferrable initially deferred for each row execute function private.recommendation_added();

------------------------------------------------------------------------------
-- Called by the site
------------------------------------------------------------------------------

-- Turns on notifications in this browser for the signed-in person, and nobody else.
create function public.register_push_device(endpoint text, p256dh text, auth text) returns void
language plpgsql security definer set search_path = '' as $$
#variable_conflict use_column
declare
  me uuid := auth.uid();
begin
  if me is null then raise exception 'Sign in first.'; end if;
  -- Also drops anything queued for the last person who used this browser.
  delete from public.push_devices d where d.endpoint = register_push_device.endpoint and d.person_id <> me;
  insert into public.push_devices (person_id, endpoint, p256dh, auth)
  values (me, register_push_device.endpoint, register_push_device.p256dh, register_push_device.auth)
  on conflict (endpoint) do update set p256dh = excluded.p256dh, auth = excluded.auth, seen_at = now()
    where push_devices.person_id = me;
  -- Ten is plenty. Otherwise one person could make the server send to thousands.
  delete from public.push_devices d where d.person_id = me and d.id not in (
    select id from public.push_devices where person_id = me order by seen_at desc limit 10);
end;
$$;
revoke execute on function public.register_push_device from public, anon;
grant execute on function public.register_push_device to authenticated;

------------------------------------------------------------------------------
-- Called only by the send-notifications function
------------------------------------------------------------------------------

-- Hands over up to 50 notifications to send now. They're set to be tried again later in case the
-- function stops halfway: after 2 minutes, then 4, then 8 and so on.
create function public.claim_notifications(secret text)
returns table (id uuid, endpoint text, p256dh text, auth text, kind text, actor uuid, name text, rec uuid, title text, comment text)
language plpgsql security definer set search_path = '' as $$
#variable_conflict use_column
begin
  if secret is null or secret is distinct from (select decrypted_secret from vault.decrypted_secrets where name = 'push_secret') then
    raise exception 'Wrong secret.' using errcode = '42501';
  end if;

  delete from private.notification_queue q using public.push_devices d
  where d.id = q.device_id and q.sent_at is null and q.try_at <= now()
    and not exists (select 1 from private.notification(d.person_id, q.kind, q.item_id));

  return query
  with due as (
    select q.id from private.notification_queue q where q.sent_at is null and q.try_at <= now()
    order by q.created_at limit 50 for update skip locked
  ), claimed as (
    update private.notification_queue q
    set attempts = q.attempts + 1, try_at = now() + interval '2 minutes' * power(2, q.attempts)
    from due where q.id = due.id returning q.*
  )
  select c.id, d.endpoint, d.p256dh, d.auth, c.kind, n.actor, n.name, n.rec, n.title, n.comment
  from claimed c join public.push_devices d on d.id = c.device_id
  cross join lateral private.notification(d.person_id, c.kind, c.item_id) n;
end;
$$;

-- Marks one as sent. If the push service said the browser is gone, forgets the browser instead.
create function public.finish_notification(notification uuid, gone boolean) returns void
language sql security definer set search_path = '' as $$
  update private.notification_queue set sent_at = now() where id = notification and not gone;
  delete from public.push_devices
  where gone and id = (select device_id from private.notification_queue where id = notification);
$$;

revoke execute on function public.claim_notifications, public.finish_notification from public, anon, authenticated;
grant execute on function public.claim_notifications, public.finish_notification to service_role;

------------------------------------------------------------------------------
-- Setup and clean-up
------------------------------------------------------------------------------

-- Made here, so nobody has to copy it anywhere.
select vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'push_secret');

-- Catches anything that was missed or failed, and gives up on it after a day.
select cron.schedule('send-notifications', '* * * * *', $$
  delete from private.notification_queue where created_at < now() - interval '1 day';
  select private.wake_sender();
$$);
-- The scheduler keeps a record of every run, which would otherwise grow forever.
select cron.schedule('clear-schedule-history', '0 4 * * *', $$
  delete from cron.job_run_details where end_time < now() - interval '2 days';
$$);
