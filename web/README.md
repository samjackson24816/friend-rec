# Friend Rec website

Needs Node and Docker Desktop. On Windows, follow [the Windows guide](../docs/windows.md) instead of installing them. From this folder:

| Command | What it does |
|---|---|
| `npm install` | First time only |
| `npm run db:start` | Starts the local database, with made-up people |
| `npm run dev` | Opens the site at http://localhost:5173 |
| `npm run preview` | Opens the real version at http://localhost:4173, with Google sign-in and the online database |
| `npm run db:test` | Checks the privacy rules. If anyone has used the test site, run `npm run db:reset` first, or some checks can fail |
| `npm run db:reset` | Puts the made-up data back |
| `npm run db:stop` | Stops the database |
| `npm run push:keys` | Makes keys for testing notifications. See below |

Pushing to `main` updates the site but not the online database. If there's a new file in `supabase/migrations`, run `npx supabase db push --remote --workdir ..` first (after `npx supabase login` and `npx supabase link --workdir .. --project-ref zfbfocqgsirwbhtctpqs`, once per computer).

Pick a test person on the sign-in page. To see both sides of something, use a private window for a second person.

## Notifications

They stay hidden until there are keys for them. The public key goes in the website's settings and the private one stays on the server.

### On this computer

1. Run `npm run push:keys`. The keys go in two files Git ignores.
2. Run `npm run db:stop`, `npm run db:start` and `npm run db:reset`, so the database has the notification tables and the function has its key.
3. Start the site, sign in, and turn on notifications in **Profile**. Use ordinary Chrome, Edge or Firefox at http://localhost:5173, not a private window.
4. Sign in as a friend in a different browser and post something.

Notifications really do go through Google or Mozilla, so this needs the internet. If nothing arrives, look at `docker logs supabase_edge_runtime_friend-rec`.

The function's wording has its own test: `npx deno test ../supabase/functions`.

### On the real site, once

Do these in order, from this folder. Log in and link first, as above.

1. **Make the keys:** `npm run push:keys -- production`. The public key goes in `.env.production`. The private one goes in `supabase/.env.production.local`, which Git ignores.
2. **Check the contact:** `VAPID_SUBJECT` in that second file is how Apple, Google and others can reach you, and they can see it. It's the site's address. It can also be `mailto:` and an email address.
3. **Give the server its keys:** `npx supabase secrets set --workdir .. --env-file "$PWD/../supabase/.env.production.local"`
4. **Update the database:** `npx supabase db push --remote --workdir ..`
5. **Add the function:** `npx supabase functions deploy send-notifications --no-verify-jwt --workdir ..`. It checks its own secret, so it doesn't need a sign-in.
6. **Tell the database where the function is.** In the Supabase dashboard's SQL Editor, run:
   ```sql
   select vault.create_secret('https://zfbfocqgsirwbhtctpqs.supabase.co/functions/v1/send-notifications', 'push_url');
   ```
7. **Turn it on:** commit `.env.production` and push to `main`. The switches appear on Profile once the site updates.

Keep the private key safe and don't make new ones without a reason. With new keys, notifications stop in each browser until its owner opens the site again.

To pause sending, run `delete from vault.secrets where name = 'push_url';`. Repeat step 6 to start again.

How it should behave is in [the design doc](../docs/design.md).
