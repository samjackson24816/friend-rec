-- Deletes the signed-in person's account. Everything they added goes with it, through the
-- "on delete cascade" on each table: profile, friends, recommendations, comments and the rest.
-- Photo files can only be deleted through the storage API, so the site does that first. This
-- refuses to go ahead if any are left, because nobody could delete them afterwards.
create function public.delete_account() returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null then raise exception 'Sign in first.'; end if;
  if exists (select 1 from storage.objects where bucket_id = 'photos' and (storage.foldername(name))[1] = me::text) then
    raise exception 'Delete your photos first.';
  end if;
  delete from auth.users where id = me;
end;
$$;
revoke execute on function public.delete_account from public, anon;
grant execute on function public.delete_account to authenticated;
