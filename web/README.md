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

Pushing to `main` updates the site but not the online database. If there's a new file in `supabase/migrations`, run `npx supabase db push --remote --workdir ..` first (after `npx supabase login` and `npx supabase link --workdir .. --project-ref zfbfocqgsirwbhtctpqs`, once per computer).

Pick a test person on the sign-in page. To see both sides of something, use a private window for a second person.

How it should behave is in [the design doc](../docs/design.md).
