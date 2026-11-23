# Whenly

Shared tasks and reminders for groups. A group agrees on what needs doing, who does it, and when; Whenly reminds everyone, even when the app is closed.

- **App:** Flutter (Android first; the same code builds for iOS and web)
- **Backend:** Supabase (login, Postgres database, server functions, scheduler)
- **Push delivery:** Firebase Cloud Messaging (FCM), used only to deliver notifications
- **App ID:** `com.skyvela.whenly`

## Features

- Email sign-up and sign-in, password reset by emailed code
- Groups: public, private (password), or hidden (invite code only)
- Roles: owner, admin, member, viewer
- Tasks: priority, deadline, reminder, repeat, assigned to one person or everyone
- Done and Snooze, per person
- Task progress is private by default; an owner or admin can share it per task
- Push notifications for new tasks, reminders, ended snoozes and overdue tasks
- Ringing alarms for tasks marked "Ring as an alarm"
- Comments on tasks
- Join by invite code or by scanning the invite QR code
- Remove and block members; an activity log for the owner and admins
- Report a group or a member, choosing a type (spam, harassment, inappropriate, scam, other)
- Messages from the Whenly team (warnings, notes, announcements), with a bell and unread count on Today
- Admin screen for staff (see below)
- Delete your account from the profile
- Light and dark theme

## Run it

1. Install Flutter and an Android emulator or phone.
2. Copy `env/example.json` to `env/dev.json` and fill in the Supabase project URL and publishable key.
3. Put the Firebase Android config at `android/app/google-services.json` (download it from the Firebase console).
4. In VS Code press **F5** (the "Whenly (dev)" launch setting), or run:

   ```
   flutter run --dart-define-from-file=env/dev.json
   ```

`env/dev.json`, `.env` and `google-services.json` are git-ignored. Never commit them.

## Project layout

```
lib/
  main.dart            start-up
  app/                 app widget, routes, bottom navigation
  core/                theme, shared widgets, helpers, Supabase providers
  features/
    auth/              sign in, sign up, forgot password
    groups/            list, create, find, join, members, settings
    tasks/             task cards, task page, task form
    today/             the dashboard tab
    notifications/     push registration, alarms, alarm page
    profile/           profile tab, theme and alarm switches, delete account
    admin/             staff-only: reports, users, groups, bans, announcements, history
    notices/           Messages screen: warnings and announcements for the user
supabase/
  migrations/          the database, in order
  functions/push/      sends queued notifications through FCM
site/                  website: home, privacy policy, terms, delete account
store/                 Play Store listing, form answers, graphics, release steps
tool/                  live test scripts, icon and screenshot generators
test/                  widget and unit tests
```

Each feature keeps its data code (`data/`) apart from its screens (`presentation/`).

## Security model

The app is never trusted. Every table has row level security, and anything sensitive runs inside a database function that checks the caller's role:

- Joining a group, passwords, invite codes, roles and removing members only happen through functions such as `join_group` and `set_member_role`.
- Group passwords are stored hashed, in a table the app cannot read. Five wrong tries lock that user out of that group for 15 minutes.
- Hidden groups never appear in search and cannot be joined by id.
- On a private task, the server does not send other people's progress to a member at all.

## Admin screen

Profile shows an **Admin** card to staff. There are two staff roles:

- **Moderator**: Reports, Users, Groups and Banned tabs.
- **Super admin**: all of that, plus making or removing moderators, the Announce tab and the History tab. The first super admin is set in the SQL Editor (see `store/RELEASE_STEPS.md`); the app can never make anyone a super admin.

What the tabs do:

- **Reports**: all reports about the same group, or the same member, are one case. A case's importance is High for harassment or scams (or 5+ people reporting), Medium for inappropriate content, Low for spam and other. Filters: groups or members, importance, type. Actions: Dismiss, Warn (says what ban follows: 1, 3, 7, 30 days or forever), Ban for a set time, Delete group (group cases only).
- **Automatic warning**: when 3 different people report the same group or member, its owner or the member gets a warning by itself. One report never warns anyone. Reporters are never named.
- **Users**: search by name or email; warn, ban, unban; super admin can make moderators. Staff cannot be warned or banned.
- **Groups**: every group, hidden ones too, with members; delete with a reason the owner sees.
- **Banned**: who is banned, why, by whom and until when; Unban.
- **Announce**: a message to every user, as a push and in Messages. At most 5 a day.
- **History**: every staff action and automatic warning.

Bans use Supabase Auth's `banned_until`, so they end by themselves. Every rule above is enforced in the database functions, not only in the app.

## How notifications work

1. A database trigger or the every-minute scheduler (`process_due_notifications`) writes rows into `notification_outbox`.
2. The database calls the `push` edge function with a secret that only the database and the function know.
3. The function claims the rows and sends them through FCM.

A normal notification is drawn by Android itself. An alarm is sent as data only; the app wakes up and rings it with the alarm sound and Done / Snooze buttons.

## Database changes

Add a new file in `supabase/migrations/` and apply it:

```
supabase db push --remote="postgresql://postgres.<project-ref>:<db-password>@<pooler-host>:5432/postgres"
```

The project ref, password and host are in the git-ignored `.env`.

## Deploying the push function

```
supabase login
supabase functions deploy push --remote=<project-ref> --no-verify-jwt
supabase secrets set --project-ref <project-ref> FCM_SERVICE_ACCOUNT="$(cat path/to/firebase-service-account.json)"
```

`--no-verify-jwt` is intended: the function is called by the database, not by a signed-in user, and checks its own secret header.

## Tests

```
flutter analyze
flutter test
```

Live checks against the real database. They use three throwaway accounts (`whenly.test1` to `3` at example.com) and clean up after themselves:

```
python3 tool/rls_test.py env/dev.json      # group security rules
python3 tool/tasks_test.py env/dev.json    # tasks, privacy, scheduler
python3 tool/moderation_test.py env/dev.json .env   # blocking, reports, staff, account deletion (needs psycopg)
python3 tool/admin_tools_test.py env/dev.json .env  # report cases, warnings, bans, admin tabs (needs psycopg)
```

Design screenshots with sample data:

```
flutter test tool/screenshots_test.dart --update-goldens --dart-define=SHOTS_DIR=/some/folder
flutter test tool/admin_screenshots_test.dart --update-goldens --dart-define=SHOTS_DIR=/some/folder
```

## App icon and splash screen

The source images are in `assets/brand/`, made from `assets/brand/source.jpg` by `tool/make_icons.py`. After changing them:

```
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

## Releasing

```
flutter build appbundle --release --dart-define-from-file=env/prod.json
```

Release builds are signed with the upload key named in `android/key.properties` (git-ignored). Without that file they fall back to the debug key.

Everything that still has to be done by hand before and during the Play Store release is in [store/RELEASE_STEPS.md](store/RELEASE_STEPS.md).

Staff accounts are made by setting `profiles.app_role` to `moderator` or `super_admin` in the database; the app cannot change it.

## Credits

- 3D icons: Microsoft Fluent Emoji, MIT licence (`assets/3d/LICENSE.txt`)
- Font: Plus Jakarta Sans, SIL Open Font Licence (`assets/fonts/OFL.txt`)
