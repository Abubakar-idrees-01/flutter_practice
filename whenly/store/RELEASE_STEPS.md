# Release steps

Everything that still needs you, in order. Each part says roughly how long it takes.

The app file to upload is:

```
build/app/outputs/bundle/release/app-release.aab
```

To build it again after a change:

```
flutter build appbundle --release --dart-define-from-file=env/prod.json
```

Before every new upload, raise the number after the `+` in `pubspec.yaml` (`version: 1.0.0+1` becomes `1.0.0+2`). Google rejects an upload that reuses a number.

---

## Part 1: Back up your signing key (5 minutes, do this first)

The signing key proves that updates come from you. If you lose it, updating the app becomes a slow support request to Google.

1. Open the folder `~/.secrets/whenly/` (in the file manager press `Ctrl+H` to show hidden folders).
2. Copy these two files to a safe place outside this computer, such as a USB drive or your private Google Drive:
   - `upload-keystore.jks`
   - `key.properties.backup`
3. Never put them on GitHub or send them to anyone.

## Part 2: Choose a support email (5 minutes)

People and Google need an address to contact you. A separate one is better than your personal one, for example a new Gmail such as `whenly.support@gmail.com`.

Tell Claude the address. It replaces `[YOUR SUPPORT EMAIL]` in the four website pages.

## Part 3: Put the website online (10 minutes)

Google requires a privacy policy link and an account deletion link. Both pages are ready in the `site/` folder.

1. Do Part 2 first, so the pages show your email.
2. Open **app.netlify.com/drop** in your browser.
3. Sign up for a free account (without one, the site is removed after an hour).
4. Drag the whole `site` folder onto the page.
5. Netlify gives you an address like `something.netlify.app`. In **Site settings → Change site name** you can change it to something like `whenly-app`.
6. Open the address and check that all four pages load.

Keep the address. You need it in Part 6.

## Part 4: Make yourself the admin (2 minutes)

1. Open your project on **supabase.com** and go to **SQL Editor**.
2. Paste this, with the email you use to sign in to Whenly:

   ```sql
   update public.profiles set app_role = 'super_admin'
   where id = (select id from auth.users where email = 'YOUR LOGIN EMAIL');
   ```

3. Click **Run**. It should say "Success. 1 row affected" (or similar).
4. Close and reopen Whenly. **Profile** now shows an **Admin** card.

## Part 5: Supabase settings for real users (15 minutes)

1. **Reset password email:** Authentication → Emails → Reset password. Add this line to the message and save:

   ```
   Your code is: {{ .Token }}
   ```

2. **Real email sender:** the built-in sender only allows about two emails an hour, which is too few for real users. Create a free account at **resend.com**, then in Supabase go to Authentication → Emails → SMTP Settings and enter the details Resend gives you.
3. **Confirm email:** after step 2 works, turn **Confirm email** back on (Authentication → Sign In / Providers → User Signups).
4. **Replace the Firebase key** (the old one was pasted in a chat):
   1. Firebase console → Project settings → Service accounts → **Generate new private key**. Save the file. Do not paste it anywhere.
   2. In the terminal, with the real path to that file:

      ```
      supabase secrets set --project-ref vkidbfilryvrkjqulfml FCM_SERVICE_ACCOUNT="$(cat /path/to/new-key.json)"
      ```

   3. Send yourself a test reminder to check that notifications still arrive.
   4. In the Firebase console, open **Manage service account permissions**, find the old key and delete it.

## Part 6: Play Console (1 to 2 hours, then waiting)

1. Go to **play.google.com/console** and create a developer account. It costs **$25, once**. Choose **Personal**.
2. Google checks your identity. This can take a few days.
3. Click **Create app**:
   - Name: `Whenly: Group Reminders`
   - Language: English
   - App, not game. Free.
4. Fill in **Store listing** using `store/listing.md`, and upload `icon-512.png`, `feature-graphic.png` and the files in `store/screenshots/`.
5. Fill in every form under **App content** using `store/play-console-answers.md`.
6. For **App access**, create the reviewer account described in that file.

## Part 7: Closed test (14 days)

Google requires new personal accounts to test with real people before going public.

1. In the Play Console go to **Testing → Closed testing** and create a track.
2. Upload `app-release.aab`.
3. Add the Gmail addresses of **at least 12 people** as testers. Ask a few extra, because some will forget.
4. Send them the opt-in link the console gives you. Each person must open it, tap **Become a tester**, and install the app from the Play Store.
5. The 12 testers must stay opted in for **14 days in a row**. Ask them to open the app a few times and tell you what breaks.
6. Fix what they find, and upload new versions to the same track.

## Part 8: Go public

1. After 14 days the console shows **Apply for production**. Answer its questions about your test honestly.
2. Google reviews the app. This usually takes a few days.
3. When it is approved, publish it.

---

## Not finished yet

These are not needed for the first release and need accounts only you can create.

| Feature | What it needs from you |
|---|---|
| Google sign-in | A Google Cloud OAuth setup. About 20 minutes together. |
| Pro subscription | An approved Play Console account with a payments profile, and a RevenueCat account. |
| iPhone version | A Mac and an Apple Developer account ($99 a year). |

## Before real users join

- Delete the three test accounts (`whenly.test1`, `2`, `3` at example.com) in Supabase → Authentication → Users.
- Decide whether to keep the database in Sydney. Moving it later means moving everyone's data.
