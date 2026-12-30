# Work log

## 2026-12-24

Built the first draft of the iOS app and wrote up how it behaves in [docs/design.md](docs/design.md). It runs in the iPhone 17 simulator with made-up friends, and everything is stored on the device.

### Built

- **Recommendations:** post with a link, a title or both. The type and title are filled in from the link. Share with all friends (including future ones) or specific friends.
- **Editing:** change or delete your own recommendations, including who they're shared with, by swiping, long-pressing or opening them.
- **For You:** friends' recommendations, newest first, with long notes cut to two lines. Posting always returns here.
- **Archive:** move friends' recommendations out of For You and view them on an Archived page.
- **Reactions:** 👀 and ❤️, shown as emoji only.
- **Comments:** styled like a social app, visible to everyone the recommendation is shared with, with a ••• menu to delete.
- **Profile:** photo, name and username, plus a Friends section with Add Friend, View Friend List and a switch to make the list private.
- **Other people's profiles:** friend and mutual counts at the top, hidden if their list is private.
- **Tabs:** For You, Add and Profile.

### Decided

- Finish the app's behavior first, then build a website to test with real people before paying for an Apple developer account.
- Website plan: Supabase, Google sign-in that carries over to the iOS app, and free hosting.
- People with a private friend list still appear on their friends' public lists.

### Not resolved

- Tapping a recommendation once seemed slow to open. We dropped it without finding out whether there's a real delay.

### Website, later the same day

- Built the website with the same pages and look as the app, running on this computer with test accounts.
- Set up the database so it enforces who can see what, with 69 checks.
- Went with the suggested answers: friend requests need accepting, and people appear only when searched for.
- The iOS app still uses made-up friends stored on the device.

- Created the real Supabase project and installed the database and title function. Email sign-up is off, so Google will be the only way in.

- Set up Google sign-in in Google Cloud, in an older unused project renamed to Friend Rec (`psychic-apex-464919-f3`). It's in testing mode, so only listed testers can sign in. Signing in with a real Google account works, tested on the version running on this computer.

- Put the site online at https://friend-rec.vercel.app. Pushing to `main` updates it.
- Opened sign-in to anyone with a Google account. Supabase now sends people back to the live site.
- Made **Add** its own page on the website instead of a form over the current page. A half-written recommendation is kept when you switch tabs, and **Clear** empties it.
- For You shows an **Add Friends** button when you have no friends.
- New accounts pick a username before reaching the app.
- Cut back on the word "friends" on the website. Sharing now says **Everyone** and **Specific People**.
- Profile shows your own email, which nobody else can see.
- Updated the iOS app to match the website: Add as its own page, friend requests, searching for people, picking a username, the empty screens and the wording. Connecting it to the real backend, with sign-in, is still to do.
- Added a guide and script for working on the website from a Windows computer: `docs/windows.md`. It also covers keeping agents running all day and using local models. Not yet run on the real computer.

## 2026-12-25

- Added blocking to the website, and moved unfriending into the same ••• menu at the top of a person's profile. The rules are in the design doc under Blocking.
- The iOS app doesn't have blocking yet.

- Set up the Windows computer with `docs/windows.md`. The website, privacy checks and agents all work there.
- Added a local coding model for 8 GB graphics cards. It passed one small practice task, after fixing a bug its own tests found.
- The Windows computer was freezing because of saved school network drives it couldn't reach. The guide now covers this.

- Checked the whole website in a browser for bugs and fixed what turned up: error messages that vanished or left a blank page, errors from double taps, edits lost by pressing Escape twice, and smaller problems with links, titles, comments and photos.

- Added steps on Profile for adding the website to an iPhone's Home Screen, with a simple icon. It opens full screen from there. Not yet tried on a real iPhone, including Google sign-in.

- Added the privacy features Apple requires to the website: deleting your account from Profile, a privacy policy link there, and agreeing to the policy when signing in. The policy now says how long information is kept and how to withdraw.
- The iOS app doesn't have these yet. Reporting and filtering posts, which Apple also requires, aren't built.

- Added notifications to the website for friend requests, accepted requests, comments and new recommendations, each with its own switch on Profile. The rules are in the design doc under Notifications.
- They're on the real site. Tested with Firefox's real delivery service, but not yet on an iPhone.

### Next time

1. Try the live site with one friend: friend request, post, react and comment.
2. Settle the open questions at the end of the design doc before inviting people you don't know.
