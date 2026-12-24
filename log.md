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

### Next time

1. Decide whether adding a friend needs their approval. Suggested: yes.
2. Decide whether people appear only when searched for. Suggested: yes.
3. Start the website: database and privacy rules first, then the pages, tested with local accounts.

The other open questions are at the end of the design doc.
