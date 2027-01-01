# Setting up Home Maintenance

Everything here uses free plans. Don't add a payment card to either service; nothing below needs one. Dashboard menus change from time to time, so a label may read slightly differently from what's written here.

You'll need about 30 minutes. Steps 1 to 4 get the app running on your computer. Steps 5 to 8 turn on the daily reminder email. Step 9 turns on the calendar feed.

## 1. Create a Supabase project

1. Sign up at [supabase.com](https://supabase.com) on the **Free** plan.
2. Create a new project. Pick the **Sydney** region, because it's closest to Brisbane, and save the database password somewhere safe.
3. Wait a minute or two for it to finish setting up.

## 2. Create the database

1. In the project, open **SQL Editor** and start a new query.
2. Paste the whole of [`supabase/migrations/20261223000000_initial_schema.sql`](../supabase/migrations/20261223000000_initial_schema.sql) and click **Run**.
3. It should say "Success. No rows returned". This creates the tables, the privacy rules and the private `attachments` storage bucket.
4. Start another new query, paste the whole of [`supabase/migrations/20261224000000_category_icons_and_defaults.sql`](../supabase/migrations/20261224000000_category_icons_and_defaults.sql) and click **Run**. It lets each category keep the icon you pick for it, and gives any account created from now on four starting categories: Exterior, Interior, Garden and Renovation. It doesn't change categories you already have. If you set up before this file existed, run it now, before the next one.
5. Start another new query, paste the whole of [`supabase/migrations/20261225000000_priorities_records_and_feeds.sql`](../supabase/migrations/20261225000000_priorities_records_and_feeds.sql) and click **Run**. It adds priorities, kinds of work (maintenance, repair, project), seasonal jobs, appliances and warranties, tradespeople, costs on completions, the weekly email setting and the calendar feed. It changes no existing data. **The app needs it**: until it is run, screens show "The database needs an update" with the file's name.
6. Start another new query, paste the whole of [`supabase/migrations/20270101000000_privacy_hardening.sql`](../supabase/migrations/20270101000000_privacy_hardening.sql) and click **Run**. It tightens the privacy rules, lets the reminder and calendar functions read only what they need, and changes no existing data.

## 3. Create your account, then switch off sign-ups

The app has no sign-up screen. You create the one account here.

1. Go to **Authentication → Users → Add user → Create new user**.
2. Enter your email and a long password that you don't use anywhere else (let your password manager make one), and tick **Auto Confirm User**. **Use the same email you will use for Resend in step 5.**
3. Go to **Authentication → Sign In / Providers** and turn off **Allow new users to sign up**. Your data is private either way, but this stops strangers making accounts. Leave **Allow anonymous sign-ins** off too.
4. Turn on two-step sign-in for your own **Supabase, Resend and GitHub accounts**. Anyone who gets into your Supabase account can see everything in the app, so that account matters most.

## 4. Run the app on your computer

1. In Supabase, open **Project Settings → API Keys** (or click **Connect**). Copy the **Project URL** and the **publishable** key, which starts `sb_publishable_`. Never use the secret or `service_role` key in the app.
2. In the project folder, copy `env.example.json` to `env.json` and paste the two values in. `env.json` is ignored by git, so it never reaches GitHub.
3. Run:

   ```sh
   flutter run -d chrome --dart-define-from-file=env.json
   ```

4. Sign in with the email and password from step 3.

The app is now usable. The steps below add the 8 am reminder email.

## 5. Create a Resend account

1. Sign up at [resend.com](https://resend.com) on the free plan, **using the same email as your app account**. Until you verify a domain of your own, Resend only delivers to the account's own email address. That's fine while you're the only user.
2. Go to **API Keys → Create API key** and give it **Sending access**. Copy the key, which starts `re_`. You'll only see it once.

## 6. Deploy the reminder function

1. In Supabase, open **Edge Functions → Deploy a new function → Via Editor**.
2. Name it exactly `send-reminders`.
3. Replace the sample code with the whole of [`supabase/functions/send-reminders/index.ts`](../supabase/functions/send-reminders/index.ts) and click **Deploy**.
4. In the function's **Details** or settings, turn **off** **Verify JWT** (sometimes labelled "Enforce JWT verification"). The daily job calls it with its own secret instead, and the function turns away any call without that secret.
5. Make a random secret for the daily job. In PowerShell:

   ```powershell
   [guid]::NewGuid().ToString('N') + [guid]::NewGuid().ToString('N')
   ```

6. Go to **Edge Functions → Secrets** and add:

   | Name | Value |
   | --- | --- |
   | `RESEND_API_KEY` | the `re_` key from step 5 |
   | `CRON_SECRET` | the random string from the last step |
   | `APP_URL` | the app's web address once it's hosted (optional for now; it's used for the links in the email) |

## 7. Test it without sending

This shows what the email would say without sending it or marking anything as reminded. Add a job due today in the app first. In PowerShell, swap in your project URL and secret:

```powershell
Invoke-RestMethod -Method Post `
  -Uri "https://YOUR-PROJECT.supabase.co/functions/v1/send-reminders?dry_run=1" `
  -Headers @{ "x-cron-secret" = "YOUR_CRON_SECRET" }
```

If that works, run it again without `?dry_run=1` to send a real email. Running it a second time sends nothing, because each job is only emailed once for each due date.

## 8. Schedule it for 8 am every day

1. Open [`supabase/cron.sql`](../supabase/cron.sql). Copy it into a new SQL Editor query, replace `<PROJECT_URL>` and `<CRON_SECRET>` with your values, and click **Run**. Don't save your edited copy into the repository.
2. That's it. Supabase now calls the function at 22:00 UTC, which is 8:00 am in Brisbane.
3. To check later that it ran: `select * from cron.job_run_details order by start_time desc limit 5;`

## Good to know

- **Pausing.** Supabase's free plan pauses a project after about a week with little activity, and a paused project sends no reminders. Using the app most weeks should keep it awake. Supabase emails a warning first, and opening the project dashboard counts as activity.
- **Storage.** The free plan holds 1 GB of files. The app shrinks photos to about 1600 pixels before uploading, which is usually a few hundred KB each.
- **Hosting.** Publishing the app to the web, so it works on your iPhone, is the next step and isn't set up yet. Build it with the command below. `--no-web-resources-cdn` keeps Flutter's own code on your site instead of loading it from Google, and the security rules in `web/_headers` need it.

  ```sh
  flutter build web --no-tree-shake-icons --no-web-resources-cdn --dart-define-from-file=env.json
  ```

## 9. Turn on the calendar feed (optional)

This lets your phone's calendar show jobs that are due. It is read-only: changes are still made in the app.

1. In Supabase, open **Edge Functions → Deploy a new function → Via Editor**.
2. Name it exactly `calendar-feed`.
3. Replace the sample code with the whole of [`supabase/functions/calendar-feed/index.ts`](../supabase/functions/calendar-feed/index.ts) and click **Deploy**.
4. Turn **off** **Verify JWT** for this function too. Calendar apps can't sign in; instead the link holds a long random code that only you know.
5. In the app, open **Settings**, and under **Reminders and calendar** tap **Turn on calendar feed**, then **Copy link**, and add it to your calendar. On an iPhone: **Settings → Calendar → Calendar Accounts → Add Account → Other → Add Subscribed Calendar**, then paste the link.

If the link is ever shared by mistake, tap **Make new link** in Settings. The old one stops working at once. **Turn off** stops the feed completely. Your calendar service (Apple, Google) keeps its own copy of what it has already read, so the feed holds only job names, dates, categories and priorities, never notes, costs or photos.

## Updating after a new version

When a new file appears in `supabase/migrations/`, run it in the SQL Editor as in step 2. When a function's `index.ts` changes, open the function in **Edge Functions**, paste the new code over the old and click **Deploy**. Its secrets and the daily schedule stay as they are.

The weekly summary email (turned on in Settings) is sent by the same daily run, on Sunday mornings, so it needs no extra schedule.

## Privacy check

Worth doing after setup, and again after any change in the Supabase dashboard.

1. **Sign-ups are off.** In PowerShell, swap in your project URL and publishable key. It should print `True`:

   ```powershell
   (Invoke-RestMethod -Uri "https://YOUR-PROJECT.supabase.co/auth/v1/settings" `
     -Headers @{ apikey = "YOUR_PUBLISHABLE_KEY" }).disable_signup
   ```

2. **Supabase finds nothing wrong.** Open **Advisors → Security Advisor** and look for errors. It is free.
3. **Files are private.** In **Storage**, the `attachments` bucket must not have a **Public** label.

**If you lose a phone or computer:** open **Settings → Sign out everywhere** in the app on another device, then change your password in the Supabase dashboard.

**If a key leaks** (pasted in a chat, a screenshot or GitHub): make a new one and delete the old one. The publishable key is the exception: it is meant to be seen. Deleting a leaked key from a file isn't enough, because GitHub keeps old versions.

**Where your data goes.** Supabase (Sydney) holds everything. Resend sees your email address and the job and appliance names in each email. Your calendar service sees the feed, if you turn it on. Nothing else gets any, and the app has no ads, analytics or tracking.

**Photos.** The app removes the hidden location from photos before uploading them. The exceptions are GIFs, files the browser can't open as a photo (such as iPhone HEIC files on Windows), and documents such as PDFs, which are kept exactly as they are.
