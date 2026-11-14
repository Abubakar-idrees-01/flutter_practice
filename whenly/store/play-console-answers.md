# Play Console answers

Answers for the forms under **Policy → App content**. They describe what the app actually does; update them if the app changes.

## Privacy policy

The website address followed by `/privacy.html`.

## App access

All features need an account. Choose **"All or some functionality is restricted"** and give Google a test login:

- Create a fresh account in the app just for reviewers (do not reuse a personal one).
- Put it in a group that already has a few tasks, so the reviewer sees real screens.
- Enter its email and password in the form, with the note: "Sign in with this account. The Groups tab has a sample group."

## Ads

**No**, the app does not contain ads.

## Content rating

Fill in the questionnaire with these answers:

- Category: **Utility, Productivity, Communication or other**
- Violence, sexual content, bad language, drugs, gambling: **No** to all
- Users can interact or exchange content: **Yes** (group names, tasks, comments)
- Shares the user's location: **No**
- Allows purchases: **No**

## Target audience

**13 and over.** The app is not designed for children.

## Data safety

**Does your app collect or share any of the required user data types?** Yes

**Is all of the user data encrypted in transit?** Yes

**Do you provide a way for users to request that their data is deleted?** Yes. Give the website address followed by `/delete-account.html`.

| Data type | Collected | Shared | Required or optional | Purpose |
|---|---|---|---|---|
| Personal info → Name | Yes | No | Required | App functionality, Account management |
| Personal info → Email address | Yes | No | Required | App functionality, Account management |
| Personal info → User IDs | Yes | No | Required | App functionality, Account management |
| Messages → Other in-app messages (comments, tasks) | Yes | No | Optional | App functionality |
| App activity → Other user-generated content (groups, tasks) | Yes | No | Optional | App functionality |
| Device or other IDs (push notification token) | Yes | No | Required | App functionality |

Everything else: **not collected**. That includes location, contacts, photos and videos, audio, files, calendar, financial info, health, web browsing, app interactions for analytics, and crash logs.

Notes for the form:

- "Shared" means given to another company for its own use. Supabase (hosting) and Firebase Cloud Messaging (notification delivery) only process data on our behalf, which Google's form counts as **not shared**.
- The camera is used on the device to read a QR code. No photo leaves the phone, so **Photos and videos: not collected**.

## Account deletion

- In-app path: **Profile → Delete my account**
- Web link: the website address followed by `/delete-account.html`

## User-generated content

The app lets people post their own text, so Google expects moderation. Whenly has:

- **Report** a group or a member from inside the app
- **Block**: owners and admins can remove a member and block them from rejoining
- **Staff review**: the Admin screen (Profile → Admin, staff accounts only) lists reports, with Dismiss, Delete group and Ban account
- Terms of Use that forbid abusive content (`/terms.html`)

## Permissions that need a declaration

| Permission | Why the app needs it |
|---|---|
| Full-screen intent (`USE_FULL_SCREEN_INTENT`) | The app's alarm feature: a task marked "Ring as an alarm" rings at its reminder time until the user taps Done or Snooze. Choose the **Alarm** use case. |
| Notifications (`POST_NOTIFICATIONS`) | Task reminders. Asked on first launch. No declaration form. |
| Camera (`CAMERA`) | Scanning a group invite QR code. No declaration form. |

## Government, financial, health, news apps

**No** to all.
