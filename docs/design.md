# Friend Rec design

Friend Rec is a small app for recommending things to friends: an article, a movie, a book, a podcast. You say what it is and why you liked it, and choose who sees it.

This document describes how the app behaves today so the website can match it. The iOS app is a working draft with made-up friends and all data stored on the device. There are no accounts and no server yet.

## Principles

- Simple and streamlined. Dark mode only.
- Use the platform's standard controls wherever possible. More styling comes later.
- Reactions are shown as emoji only, never with a visible text label.

## Layout

The bottom bar has three items.

| Item | What it does |
|---|---|
| **For You** | Friends' recommendations, newest first |
| **Add** | Opens the new recommendation form over the current page |
| **Profile** | Your profile, friends and own recommendations |

### For You

- Shows every recommendation you can see from friends, except ones you archived. Your own never appear here.
- The top left button opens **Archived**. The top right **+** opens the same form as **Add**.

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
| Share with | **All Friends** (default) or **Specific Friends**, with at least one selected |

- **Title from link:** if the title is empty, the page's title is filled in shortly after typing stops. It never replaces a title you wrote.
- **Type from link:** guessed from the address until you pick one yourself. Unknown sites count as Article. With no link, the default is Other. The site list is in [`MediaType.swift`](../FriendRec/MediaType.swift).
- **Choosing friends:** each friend is a row with photo, name, username and a circular checkbox.
- **After posting:** you always return to the main For You page.
- **After editing or cancelling:** you stay where you were.

### Your profile

- Photo, name and username, with **Edit**.
- **Friends** section: **Add Friend**, **View Friend List**, and the **Show My Friends** switch.
- Your own recommendations, newest first.
- **Reset Sample Data**, for testing only. The website should not have it.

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
- **Add Friend** or **Remove Friend**. Removing asks for confirmation.

## Rules

### Who can see a recommendation

There is one rule, and everything else follows from it. You can see a recommendation if:

- you wrote it, or
- the author is currently your friend, **and** it was shared with all friends or with you specifically.

As a result:

- New friends can see older all-friends recommendations.
- Removing a friend hides each person's recommendations from the other straight away.
- Taking someone off a recommendation's audience hides it from them. Their earlier comments and reactions stay.

The author sees exactly who a recommendation was shared with. Recipients of a limited one see only "Shared with select friends". They may still recognize others from their comments and reactions.

### Reactions

- There are two, 👀 and ❤️. You can use either, both or neither, and take them back.
- They are gray until you use them, then in color. A count appears once anyone has reacted.
- You can't react to your own recommendation, but you see the counts.
- Screen readers say "Tried it" and "Loved it".

### Comments

- Everyone who can see a recommendation can see all its comments and reactions, and can add their own.
- You can delete your own comments, and any comment on your own recommendation. Comments can't be edited.

### Editing, deleting and archiving

- Only the author can edit or delete a recommendation. Everything in the form can be changed, including the audience. The date, comments and reactions are kept.
- Deleting a recommendation or comment happens immediately, with no confirmation.
- You can archive other people's recommendations, not your own. Archiving only affects your own For You page, and nobody else is told. The recommendation still appears on its author's profile.

| Action | In the app | On the website |
|---|---|---|
| Edit or delete your own recommendation | Swipe left or long-press; Edit is also on its page | ••• menu |
| Archive or unarchive | Swipe left, long-press, or the button on its page | ••• menu, and the button on its page |
| Delete a comment | ••• menu, swipe left or long-press | ••• menu |

The website column is a proposal, since swiping and long-pressing don't suit a mouse.

### Friends and privacy

- Friendship always goes both ways.
- **Show My Friends** controls whether other people can see your friend list.
- When a list is private, its friend and mutual counts are hidden too, because even a mutual count reveals part of the list.
- Someone with a private list still appears on the lists of friends who show theirs. This was a deliberate choice.

## Website plan

The website comes first so the idea can be tested with real people before paying for an Apple developer account. It should have the same pages and dark look as the app.

- **Backend:** Supabase, on its free plan. The iOS app will later use the same one.
- **Sign-in:** Google. The same account will work in the iOS app. Sign in with Apple is added there later and linked to the existing account.
- **Hosting:** a free static host, such as Cloudflare Pages.
- **Order:** build and test with local test accounts first, then set up Google sign-in and put it online.

### Proposed data

| Table | Holds |
|---|---|
| `profiles` | Name, username, photo, whether the friend list is shown |
| `friendships` | One row per pair of friends |
| `recommendations` | Author, type, link, title, note, date, whether it is for all friends |
| `recommendation_recipients` | The chosen friends, for limited recommendations |
| `reactions` | Recommendation, person, 👀 or ❤️ |
| `comments` | Recommendation, author, text, date |
| `archives` | Recommendation and the person who archived it |

The database must enforce the rules above with row-level security. Hiding things on the page is not enough. In particular:

- `recommendation_recipients` is readable only by the author. Each recipient can learn only that they are included.
- `archives` is readable only by the person who archived.
- `friendships` must not reveal a private list, while still letting that person appear on friends' public lists.
- Friend and mutual counts come from a database function that returns nothing for private lists.

### Things that differ from the app

- **Page titles:** a browser can't read other websites' titles directly, so this needs a small server function. It must refuse private and internal addresses.
- **Usernames:** the app only checks against sample people. The database must guarantee they are unique.
- **Photos:** need file storage. Keep the crop, which also strips location data.

## Open questions

1. **Friend requests.** Adding someone is instant in the draft. With real people, should they have to accept? This matters because adding a friend shows you their all-friends recommendations. Suggested: yes.
2. **Finding people.** The draft lists everyone who isn't your friend yet. Suggested: show people only when searched for.
3. **Confirm before deleting a recommendation?** There is no undo, and its comments go with it.
4. **Notifications** for new recommendations, comments and friend requests don't exist yet.
5. **Blocking, reporting and deleting your account** don't exist yet. They should be settled before opening it to people you don't know.
