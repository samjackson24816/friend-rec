# Friend Rec design

Friend Rec is a small app for recommending things to friends: an article, a movie, a book, a podcast. You say what it is and why you liked it, and choose who sees it.

This document describes how the app and website behave. The iOS app is a working draft with made-up friends and all data stored on the device. The website has the same pages, backed by a real database with accounts, and is online. Differences are listed under [Website](#website).

## Principles

- Simple and streamlined. Dark mode only.
- Use the platform's standard controls wherever possible. More styling comes later.
- Reactions are shown as emoji only, never with a visible text label.

## Layout

The bottom bar has three items.

| Item | What it does |
|---|---|
| **Recs For You** | Friends' recommendations, newest first |
| **Add** | The new recommendation form, on its own page |
| **Profile** | Your profile, friends and own recommendations |

### Recs For You

- Shows every recommendation you can see from friends, except ones you archived. Your own never appear here.
- The top left button opens **Archived**. The top right **+** goes to the same page as **Add**.
- With no friends yet, it shows a **Find People** button that opens the friend search.

### A recommendation in a list

Shows the author's photo and name, how long ago it was posted, title, type, note, link (site name only), who it was shared with, reactions and comment count.

- Titles and notes are cut to two lines in lists. The recommendation's own page shows them in full.
- The author is left out on profile pages, where it is obvious.
- Selecting it opens its own page. Selecting the link opens the website.

### A recommendation's own page

From top to bottom:

1. The full recommendation.
2. One line per reaction in use, with the names of everyone who reacted.
3. Comments, oldest first.
4. A comment box fixed to the bottom.

The top right button is **Edit** on your own recommendation and **Archive** or **Unarchive** on anyone else's.

Comments look like they do in social apps: round photo, bold name, short time ("6m ago"), text underneath, no boxes or dividers.

### New and edit form

| Field | Rules |
|---|---|
| Link | Optional. Must be a web address; `https://` is added if missing |
| Title | Required if there is no link. If left blank with a link, the site name is used |
| Type | Article, Video, Podcast, Movie, TV Show, Book, Music, Game or Other |
| Why you recommend it | Required |
| Share with | **Everyone** (default, meaning all your friends) or **Specific People**, with at least one selected |

- **Title from link:** if the title is empty, the page's title is filled in shortly after typing stops. It never replaces a title you wrote.
- **Type from link:** guessed from the address until you pick one yourself. Unknown sites count as Article. With no link, the default is Other. The site list is in [`MediaType.swift`](../FriendRec/MediaType.swift).
- **Choosing friends:** each friend is a row with photo, name, username and a circular checkbox.
- **After posting:** you always return to the main Recs For You page.
- **After editing or cancelling an edit:** you stay where you were.
- **Leaving Add without posting:** what you typed is kept until you post, choose **Clear**, or reload the website or quit the app.

### Your profile

- Photo, name and username, with **Edit**.
- **Friend requests** with **Accept** and **Decline**, when there are any. The Profile tab shows how many.
- **Requests you sent** on the website, with **Cancel**, while any are waiting. One that was declined just disappears.
- On the website, each of those two lists shows three people at most, then **View All**, which opens the full list on its own page.
- **Friends** section: **Add Friend**, **View Friend List**, and the **Show My Friends** switch.
- **Blocked People**, in the Friends section, once you've blocked someone.
- **Add to Home Screen (iOS)**, in the Friends section of the website, only on iPhones and iPads. It shows the steps, since a website can't add itself. It's hidden once the site is opened from its icon. The steps also pop up by themselves once in each browser, after signing in, unless they've been opened before. **Not Now** closes them.
- **Notifications** on the website. See [Notifications](#notifications).
- Your own recommendations, newest first.
- **Privacy Policy**, **Sign Out** and **Delete Account** on the website. The app has **Reset Sample Data** instead, for testing only.

Deleting your account:

- Asks for confirmation, then happens right away and can't be undone.
- Removes everything you added, including your comments on other people's recommendations, and everyone's comments on yours.
- Also removes blocks in both directions, so someone who was blocked and makes a new account isn't blocked any more.
- Signs out your other devices the next time they load anything.

Editing a profile:

- The photo is optional and cropped to a small square. Without one, initials are shown.
- The name can't be empty.
- The username is 3 to 20 characters: lowercase letters, numbers, periods and underscores. It must be unique. Capitals are converted and a leading `@` is dropped.
- Changes show up everywhere, including on older comments.

### Another person's profile

- A compact header: photo, username and one line such as "3 friends · 1 mutual".
- Their recommendations that you can see.
- If you're friends, **What they can see from you**.
- Their friend list, or a note that it is private.
- **Add Friend**, **Accept Request** or **Cancel Request** if you aren't friends.
- A ••• menu with **Unfriend**, if you're friends, and **Block**. Both ask for confirmation.
- If you blocked them, only their photo, name, username and **Unblock**.

## Rules

### Who can see a recommendation

There is one rule, and everything else follows from it. You can see a recommendation if:

- you wrote it, or
- the author is currently your friend, **and** it was shared with all friends or with you specifically.

As a result:

- New friends can see older all-friends recommendations.
- Removing a friend hides each person's recommendations from the other straight away.
- Taking someone off a recommendation's audience hides it from them. Their earlier comments and reactions stay.

The author sees exactly who a recommendation was shared with. Recipients of a limited one see only "Shared with specific people". They may still recognize others from their comments and reactions.

### Reactions

- There are two, 👀 and ❤️. You can use either, both or neither, and take them back.
- They are gray until you use them, then in color. A count appears once anyone has reacted.
- You can't react to your own recommendation, but you see the counts.
- Screen readers say "Tried it" and "Loved it".

### Comments

- Everyone who can see a recommendation can see all its comments and reactions, and can add their own.
- You can delete your own comments, and any comment on your own recommendation. Comments can't be edited.
- On the website, a half-written comment is kept until you send it or reload.

### Editing, deleting and archiving

- Only the author can edit or delete a recommendation. Everything in the form can be changed, including the audience. The date, comments and reactions are kept.
- Deleting a recommendation or comment happens immediately, with no confirmation.
- You can archive other people's recommendations, not your own. Archiving only affects your own Recs For You page, and nobody else is told. The recommendation still appears on its author's profile.

| Action | In the app | On the website |
|---|---|---|
| Edit or delete your own recommendation | Swipe left or long-press; Edit is also on its page | ••• menu |
| Archive or unarchive | Swipe left, long-press, or the button on its page | ••• menu, and the button on its page |
| Delete a comment | ••• menu, swipe left or long-press | ••• menu |

Swiping and long-pressing don't suit a mouse, so the website uses menus.

### Friends and privacy

- Friendship always goes both ways.
- **The other person has to accept.** Until then neither of you sees anything new. Either person can take the request back or decline it, and nobody is told. If you both ask, you become friends.
- **People appear only when searched for,** by name or the start of a username, with at least two letters. Nobody can list everyone.
- **Unfriending** hides each person's recommendations from the other. The other person isn't told, and either can ask again.
- **Show My Friends** controls whether other people can see your friend list.
- When a list is private, its friend and mutual counts are hidden too, because even a mutual count reveals part of the list.
- Someone with a private list still appears on the lists of friends who show theirs. This was a deliberate choice.

### Blocking

- Blocking ends the friendship and removes any request between you.
- **They can't find you.** To them, you aren't in search or on friend lists, your profile says "Person Not Found", and your comments and reactions are gone, even on their own recommendations.
- **You don't see them either,** except in **Blocked People** and on your own recommendations. Your friends can still see their comments there, so you need to be able to delete them.
- Mutual friends still see both of you.
- They aren't told, but could work it out.
- Unblocking doesn't make you friends again. Someone has to ask.

### Notifications

Only on the website so far. There are four, and nothing else sends one:

| When | It says | It opens | Its switch |
|---|---|---|---|
| Someone sends you a friend request | "Maya Torres sent you a friend request" | Your profile | Friend Requests |
| Someone accepts yours | "Maya Torres accepted your friend request" | Their profile | Accepted Requests |
| Someone comments on your recommendation | "Maya Torres commented on The Bear", and the start of the comment | The recommendation | Comments |
| A friend posts something you can see | "Maya Torres recommended Spirited Away" | The recommendation | New Recommendations |

- **Never about** reactions, edits, your own actions, declining, cancelling, unfriending or blocking.
- **They follow the privacy rules above,** checked when something happens and again just before sending. You hear nothing about something you can't see, or from someone on either side of a block. Once one is on its way to your device, it can't be taken back.
- **They're off until you turn them on,** separately in each browser, with **Notifications on This Device**. Only then does the browser ask for permission. Turning off one kind applies to all your devices.
- **iPhones and iPads** need iOS 16.4 and the site opened from the Home Screen. In Safari, Profile shows the steps for adding it instead.
- **If they can't be used,** because of the browser or because you blocked them, Profile says so.
- **Signing out turns them off** in that browser, and so does someone else signing in there.
- **Asking again:** if someone takes back a friend request and sends it again within a day, you're told once.
- **Opening one** uses the window you already have open, and keeps anything half-written. If a form is open, the page opens after you close it.
- **If sending fails,** it's tried again for a day. Posting, commenting and adding friends never wait for it. In the rare case that one is sent twice, the second replaces the first.

## Website

The website comes first so the idea can be tested with real people before paying for an Apple developer account. The code is in `web/` (React) and `supabase/` (database and server function).

- **Backend:** Supabase, on its free plan. The iOS app will later use the same one.
- **Sign-in:** Google. The same account will work in the iOS app. Sign in with Apple is added there later and linked to the existing account. The website sends people to Google and straight back, not through Supabase, so Google shows the website's address. Each address the site runs at has to be listed in Google Cloud. The local version signs in as made-up people instead.
- **Hosting:** Vercel, on its free plan for personal projects. It builds the `web` folder from GitHub on every push.
- **Address:** https://friend-rec.vercel.app, open to anyone with a Google account.

### Data

| Table | Holds |
|---|---|
| `profiles` | Name, username, photo, whether the friend list is shown |
| `friendships` | One row per pair of friends |
| `friend_requests` | Who asked whom |
| `blocks` | Who blocked whom. Only the person who blocked can read it |
| `recommendations` | Author, type, link, title, note, date, whether it is for all friends |
| `recommendation_recipients` | The chosen friends, for limited recommendations |
| `reactions` | Recommendation, person, 👀 or ❤️ |
| `comments` | Recommendation, author, text, date |
| `archives` | Recommendation and the person who archived it |
| `push_devices` | Browsers to notify: person, address and keys. Nobody can read the keys, and you can see and remove only your own |
| `notifications_off` | The kinds each person turned off |
| `notification_queue` | Notifications waiting, and those from the last day. The site can't reach it |

The database enforces the rules above, not the pages. The rules are in [the migrations](../supabase/migrations) and checked by [the privacy tests](../supabase/tests/privacy.test.sql). In particular:

- Signed-out visitors can read nothing except profile photos, if they have a photo's exact address.
- Only the author can read `recommendation_recipients`, and only the person who archived can read `archives`.
- `friend_ids()` returns nothing for a private list. Counts are worked out from it, so they are hidden too.
- Friendships are created only by accepting a request.
- `delete_account()` deletes only your own account, and refuses while you still have photo files, since nobody could remove them afterwards.
- Posts are saved through `save_recommendation()`, so a post and its audience always change together.
- The database decides who is notified. [A server function](../supabase/functions/send-notifications/index.ts) only collects what's waiting and sends it, using a secret that only it and the database know.
- Notifications are sent only to the push services of Google, Apple, Mozilla and Microsoft, so nobody can make the server contact another address.

### Things that differ from the app

- **Privacy policy and deleting your account:** only on the website so far. Apple requires both in the app, plus the policy's address on its App Store page.
- **Notifications:** only on the website so far.
- **Blocking:** only on the website so far. The app has **Remove Friend** at the bottom of a profile instead of **Unfriend** in a menu.
- **Accounts:** the app has none yet, so there is no sign-in, sign-out or email. It asks for a username the first time it opens. Its made-up people never answer requests, but one of them sends you one.
- **New accounts:** get their name from Google and pick a username before reaching the app. Both can be changed later. Until they pick, they have a made-up username. Your email address shows on your own Profile tab and nowhere else.
- **Page titles:** a browser can't read other websites' titles, so [a server function](../supabase/functions/page-title/index.ts) does. It requires sign-in and refuses private and internal addresses.
- **Updates:** other people's changes appear when you return to the page or do something, not live.
- **Size limits:** Recs For You holds the newest 1,000 recommendations you can see, including your own and archived ones.

## Open questions

1. **Confirm before deleting a recommendation?** There is no undo, and its comments go with it.
2. **Reporting** doesn't exist yet. It should be settled before opening it to people you don't know. Apple also requires it for apps where people post things, along with a way to filter offensive posts ([guideline 1.2](https://developer.apple.com/app-store/review/guidelines/#user-generated-content)).
