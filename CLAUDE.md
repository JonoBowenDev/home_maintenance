# CLAUDE.md

Guidance for Claude Code when working in this repository. Keep it current: when a decision is made or useful context comes up (requirements, architecture, conventions, gotchas), add it to the relevant section below.

## Project overview

**Home Maintenance** is a Flutter web app for tracking the jobs a home needs, organised by category (usually a room), with reminders and a history of work done.

Status: second iteration built (redesign plus priorities, seasonal jobs, records, search, PDF export, calendar feed and weekly email, 25 Dec 2026). Needs every migration up to `20270101000000_privacy_hardening.sql` run and the functions redeployed. Not yet hosted; Jonathan sets up Supabase and Resend by following `docs/SETUP.md`.

Repository: https://github.com/JonoBowenDev/home_maintenance (public since about 1 Jan 2027, default branch `main`).

Goal: replace Todoist for Jonathan's home jobs. Keep them separate from other tasks, say when each is due again, and keep photos and files with each job. Single user for now.

**Read `docs/PRODUCT.md` before building or changing a feature.** It has the full behaviour, screens and sample jobs. Items marked "(proposed)" there or here are not confirmed: check with Jonathan before building on one, then remove the mark.

**Free plans only.** Jonathan has said not to sign him up for anything paid. Don't create accounts for him; write setup steps instead.

## Requirements & features

- Four kinds of job: repeating, seasonal (due in set months each year; `SeasonalSchedule`, `kind = 'seasonal'`), one-off with a due date, and one-off with no date. Each job also has a priority (urgent, soon, normal), a kind of work (maintenance, repair, project) and optionally an appliance.
- Every job belongs to one category. Categories are created and named freely in the app, so never hard-code a list of them.
- Every completion is kept for good, with its date, notes and photos, and shown as a timeline on the job. Never overwrite or delete history when a job repeats, is edited or is removed. Jobs are archived, never deleted.
- A repeating job is next due one interval after the day it was **done**, never the day it was scheduled.
- Reminders are one email at 8 am Brisbane time listing the jobs due that day, grouped by category with a link to each. An overdue job stays at the top of the list and isn't emailed again. Missed days catch up. No push or browser notifications. Jobs with no date never send one.
- Photos and files can be attached to jobs that are to do, jobs that are done, and appliances.
- Completions can record who did it (a tradesperson) and the cost (Jonathan decided on 25 Dec 2026).
- Upcoming dates are shown as a list, with a small two-week calendar strip above it (Jonathan asked for it on 24 Dec 2026; tapping a day shows that day's jobs). Keep it small: don't grow it into a full calendar view.
- Screens: Upcoming, Anytime, Categories, History, Records (appliances, tradespeople, export, starter jobs), Job, Add/Edit job, Search, Settings. "Anytime" is the screen for one-off jobs with no date (it was called "Someday"). The code and database still call that kind `someday` (`SomedaySchedule`, `kind = 'someday'`); the route is `/anytime`.
- Scope: maintenance, repairs and projects, not chores (decided 25 Dec 2026). Rule shown in Settings: would skipping it lead to damage, a repair bill, a safety risk or a voided warranty, or does it fix or improve the house?
- Categories are places plus "Systems & appliances". Repair or project is the kind of work, not a category.
- Web app first. Design for phone size (iPhone Safari) and make it work on a computer too.
- Not in the first version: sharing, native apps.

## Privacy rules

Jonathan has made data privacy paramount. These rules win over convenience; ask him before weakening one.

- **Public repository.** Anyone can read the code, docs, commits and pull requests. Never commit keys, his address, real serial numbers, real tradespeople, or screenshots or files from his real account. Use made-up sample data.
- **New tables** start closed. Each needs `owner_id`, row level security, policies limited to `authenticated` that check `owner_id = (select auth.uid())`, checks that linked rows have the same owner, and only the grants it uses. Nothing for `anon`.
- **Run `supabase/tests/run.sh`** after any SQL change (needs Postgres; GitHub runs it on every pull request). It checks every table, and that one person can't reach another's data. Add a check for each new link between tables. Never loosen it to make it pass.
- **Edge Functions** use the service role, which skips row level security. Grant it only the tables and columns a function uses, filter by owner, and keep personal details out of replies and logs.
- **Send out as little as possible.** No analytics, ads, trackers or error-reporting services. The calendar feed never includes notes, costs, tradespeople or files. A new outside service needs Jonathan's yes, and its address added to `web/_headers`.
- **Photos** go through `shrinkPhoto` (or `image_picker` with a quality set), which removes their hidden GPS location.
- **Anything that shares data starts off**, and can be turned off again.

## Architecture

- **Backend:** Supabase through `supabase_flutter`, for the database, sign-in, and photo and file storage. The schema is in `supabase/migrations/`; there is no Supabase CLI on this machine, so SQL is pasted into the dashboard's SQL Editor. Add schema changes as new numbered migration files, never by editing an applied one.
- **Sign-in:** email and password only. No sign-up screen: the one user is created in the Supabase dashboard and sign-ups are switched off. Don't use magic links: an iPhone Home Screen web app can't receive them.
- **Access rules:** row level security on every table, and the `attachments` bucket is private, so only the signed-in owner can read their data. There are no delete policies or grants on jobs, completions or attachments (history is kept). The `service_role` also has only the grants the Edge Functions use. Never put the Supabase secret key or the Resend key in the app or the repository; they belong in Supabase's own secret storage.
- **Finishing a job:** the `complete_job` Postgres function inserts the completion and updates the job in one transaction. The app computes the next due date (`planCompletion` in `lib/domain/due_rules.dart`) and passes it in.
- **Photos and files:** stored in the bucket under `<user id>/<job id>/<uuid>-<name>`. The database stores the path, not the contents. Shown through signed URLs that last 10 minutes. Photos are shrunk to 1600 px at 80% quality by `image_picker` before upload.
- **State:** `flutter_riverpod`. `lib/data/providers.dart` loads each list whole (categories, jobs, completions, attachments) and screens filter it. After a change, invalidate the list that changed. Repository providers are overridden in `main.dart` (Supabase) and in tests (fakes).
- **Routing:** `go_router` with path URLs (`/jobs/<id>`, not `/#/jobs/<id>`), so email links open a job. Signed-out visitors are sent to `/sign-in?from=...` and returned afterwards. The host must serve `index.html` for unknown paths.
- **Reminder emails:** Supabase Cron (`supabase/cron.sql`, 22:00 UTC) calls the `send-reminders` Edge Function (`supabase/functions/send-reminders/index.ts`), which sends one email per owner through Resend. It is authorised by an `x-cron-secret` header, with the gateway's JWT check off. `?dry_run=1` returns the emails without sending.
- **Reminder tracking:** `jobs.last_reminded_for` records which due date each job was last emailed for. Each run sends jobs due today or earlier that haven't been emailed for that date, so a rerun never sends twice and a missed day catches up. Changing a job's due date (editing, or finishing a repeating job) clears it.
- **Configuration:** `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` come from `--dart-define-from-file=env.json` (gitignored; copy `env.example.json`). Without them the app shows a "setup needed" screen.
- **Settings:** `/settings`, opened from the gear on each main screen. Light, dark or device theme, saved in the browser with `shared_preferences` (`lib/data/settings.dart`); losing it only resets the choice. Also the weekly email switch and calendar feed link (stored in the `user_settings` table, created on first read), tools (add common jobs, tidy job names), the "Add sample job" button and sign-out.
- **Drag and drop:** `FileDropZone` (`desktop_drop`) on the Job screen and the Done panel. Dropped photos are shrunk in the browser with a canvas (`lib/services/image_shrink_web.dart`, picked by a conditional import so tests use a stub).
- **Category icons:** `categoryIconOptions` in `lib/features/common/category_icons.dart` lists every icon with a stable key and the words that choose it (Renovation → construction, Bathroom → shower). `iconFor(category)` uses the picked icon (`categories.icon`, a key from that list) or else guesses from the name. It is a keyword list, not AI: Jonathan asked for AI, but that needs a paid service, so the picker (`lib/features/categories/icon_picker.dart`, opened from the category screen) covers names the list misses. Add words there for new rooms. Never rename a key: saved categories point at it.
- **Default categories:** a trigger on `auth.users` gives each new account Exterior, Interior, Garden, Renovation and Systems & appliances, and a `user_settings` row. Existing accounts are untouched.
- **Database version:** the app needs every migration run. A missing column, table or function shows "The database needs an update" naming `latestMigration` in `lib/features/common/errors.dart`: bump that constant with each new migration.
- **Sample job:** `lib/features/settings/sample_job.dart` adds "Service hot water system (sample)" with three completions, notes, three drawn PNG photos and a generated PDF (`lib/services/sample_files.dart`), through the normal repositories. Like all history it can only be archived, not deleted.
- **Weekly email and warranties:** the same daily `send-reminders` run also warns once about warranties ending within 30 days (`assets.warranty_reminded_for`), lists urgent undated jobs under "Also urgent", and on Sundays sends the weekly email to owners with `user_settings.weekly_email` (tracked by `weekly_sent_for`; `&weekly=1` forces it for testing).
- **Calendar feed:** the `calendar-feed` Edge Function (JWT check off) returns an ICS file for `?token=<user_settings.calendar_token>`. All-day events; a seasonal job spans its month. A null token means off, which is how accounts start; Settings turns it on, replaces the token, or turns it off.
- **Quick actions:** ticking off or pushing back a job from a list (`lib/features/common/quick_actions.dart`) hides it at once (`pendingJobIdsProvider`) and saves only when the 5-second Undo message closes without Undo. That keeps "never delete history" true: an undone tick was never recorded.
- **Layout:** `lib/features/common/layout.dart` has the breakpoints (720 wide: navigation rail, Add job at the top of the rail, Search and Settings at its bottom; 1200: two panes, a job opens beside the list via `selectedJobIdProvider`) and `mainAppBar`/`phoneFab`. On phones (< 600) a job row puts its due text in the subtitle instead of a trailing chip.
- **Records:** `lib/features/records/` (appliances = `assets` table, tradespeople = `contacts` table, PDF export). Appliance files are stored under `<user id>/assets/<asset id>/...`; an attachment belongs to exactly one of a job or an asset.
- **PDF export:** `lib/services/maintenance_record.dart` builds it with the `pdf` package (pure Dart, works on web); `lib/services/download.dart` saves it (browser Blob, or a stub that records the file in tests). The PDF's built-in fonts only cover Latin-1, so text goes through `_t`.
- **Starter jobs:** `lib/domain/starter_jobs.dart`, about 25 south-east Queensland jobs, matched to categories by icon key or name.
- **Folders:** `lib/data/` (repositories, providers, row mapping), `lib/domain/` (models, `LocalDate`, due-date rules), `lib/features/<name>/` (screens; shared widgets in `features/common/`), `lib/services/` (file picking).

Rules for data:

- Use UUIDs for ids, not auto-incrementing numbers.
- Store the owner's user id and created and updated times on every record.
- Screens go through repositories and never call Supabase directly.

## Tech stack

- Flutter 3.50 (stable), Dart SDK `^3.14.3`
- Material widgets come from the `material_ui` package: import `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`.
- Dart dot-shorthand syntax is in use (e.g. `.fromSeed(...)`, `mainAxisAlignment: .center`).
- Packages: `supabase_flutter`, `flutter_riverpod` 3, `go_router`, `image_picker` (photos), `file_picker` 13 (other files; `FilePicker.pickFile()` is static), `url_launcher` (open files), `uuid` (storage file names), `flutter_web_plugins` (path URLs), `desktop_drop` 0.8 (drag files in), `pdf` (build the exported maintenance record; pure Dart so it works on web), `shared_preferences` (theme choice), `web` (browser canvas for shrinking dropped photos).
- Lints: `flutter_lints` (see `analysis_options.yaml`).
- Platforms scaffolded: Android, iOS, web, Windows, macOS, Linux. Only web is targeted for now.
- Planned hosting: Cloudflare Pages or Netlify (free), deployed by a GitHub Action. Not set up yet.

## Commands

```sh
flutter pub get                                              # install dependencies
flutter run -d chrome --dart-define-from-file=env.json       # run the web app
flutter build web --no-tree-shake-icons --no-web-resources-cdn --dart-define-from-file=env.json   # production build
flutter analyze                                              # static analysis / lints
flutter test                                                 # run tests
flutter test --platform chrome test/image_shrink_test.dart   # photo privacy test (needs a browser)
supabase/tests/run.sh                                        # database privacy tests (needs Postgres)
dart format .                                                # format code
```

## Conventions

- Keep due-date rules in plain Dart in `lib/domain/`, with no Flutter imports, and unit test them. Cover jobs done late, jobs done early, and month ends (31 January plus one month).
- Due dates are calendar dates with no time of day: use `LocalDate` (`lib/domain/local_date.dart`), stored as Postgres `date`. Don't use `DateTime` or UTC timestamps for them.
- Pass "today" in as a parameter rather than calling `DateTime.now()` inside the rules. Screens read `todayProvider`, which tests override.
- Widget tests use the in-memory fakes in `test/support/fakes.dart` (seeded with the sample jobs from `docs/PRODUCT.md`) at iPhone size. Keep the fakes following the same rules as the database.
- Run `dart format .`, `flutter analyze` and `flutter test` before finishing a change.
- This is Jonathan's first app with Claude Code: explain steps plainly, and say why when adding a package.
- Use sentence case for all text: titles, buttons, labels and menu items ("Photos and files", "Mark as done"). That is Material Design's rule, which this app follows. Hints that are full sentences end with a full stop.

## Notes & gotchas

- `web/_headers` holds the security headers Cloudflare Pages and Netlify send. Its Content-Security-Policy blocks anything not listed, so a production build needs `--no-web-resources-cdn`. Check a build served with those headers after adding a package that loads anything.
- Supabase no longer gives new tables any grants by default, `service_role` included, so migrations must grant each role explicitly.
- Avoid packages that don't support web, and don't use `dart:io` for files.
- **Build web with `--no-tree-shake-icons`.** On this Flutter version the icon tree shaker gets an empty `recorded_uses_js.json` and keeps only 3 glyphs, so release builds show blank icons. Debug runs are unaffected.
- Keep actions as visible buttons, not in a ⋮ menu: Jonathan couldn't find the menu. On the Job screen "Mark as done" is a full-width button under the due date (it was a floating button in the bottom-right corner, too far away on a computer), then Edit and Archive. The category chip opens a menu to move the job. The category screen has Change icon, Rename and Delete buttons. `debugShowCheckedModeBanner` is off because the DEBUG ribbon covered the top-right corner.
- Give every `FloatingActionButton` `heroTag: null`. The tab shell keeps visited tabs alive, so two buttons with the default hero tag throw "multiple heroes share the same tag" when a page opens. Widget tests that only visit one tab won't catch this.
- `image_picker` also exports a `PickedFile` class; import it with `hide PickedFile` where our `PickedFile` is used.
- In Riverpod 3, `Override` is imported from `package:flutter_riverpod/misc.dart`.
- `flutter pub` warns that Windows Developer Mode is off (no symlinks). That only matters for desktop builds; web is fine.
- In RLS policies, qualify columns inside `exists (...)` subqueries with the table name (`attachments.job_id`); an unqualified name can bind to the subquery's own table.
- Supabase Cron runs in UTC. 8:00 am in Brisbane is 22:00 UTC the day before (no daylight saving), so the function works out "today" in Brisbane time.
- Without a verified domain, Resend only sends to the email address on the Resend account. That is enough while Jonathan is the only user, as long as his app account uses the same email.
- Safari can delete data a site keeps in the browser after 7 days of browser use without a visit, so never keep the only copy of anything there.
- Supabase's free plan pauses a project after about a week without enough database use, which would stop reminders. Its docs don't say whether scheduled jobs count as use. It emails a warning about a week before; opening the project in the dashboard or using the app counts as activity. Jonathan has chosen to stay on the free plan.
- The free plan also holds 1 GB of files in total. Photos are kept for good, so they're shrunk before uploading.
- The Edge Function and SQL haven't been run against a live project from this machine (no Supabase CLI or Deno). Check them during setup.
- The web icons (`web/favicon.png`, `web/icons/`, including `apple-touch-icon.png` for the iPhone Home Screen) are drawn by `tool/make_icons_test.dart`: a white house with a yellow tick on green. Rerun it with `flutter test tool/make_icons_test.dart` after changing the design.
- A `SnackBar` with an action stays until tapped in this `material_ui` version unless it has `persist: false`.
- In widget tests every glyph of the test font is a square as wide as the font size, so text is far wider than in a browser. Rows that look fine in Chrome can wrap or overflow in tests; check real layouts with screenshots.
- Widget tests and snack bars: settle with `pumpAndSettle()` after showing one (a single long `pump` skips the slide-in, so its button can't be tapped), then `pump(undoWindow)` and `pumpAndSettle()` to let it close.
- Python isn't installed on this machine. Use Dart (a script under `tool/`) or PowerShell for one-off scripts.
- Widget tests: drawing images (`toImage`) needs real time, so the sample job test steps with `tester.runAsync`. Settings is a lazy `ListView`, so use `scrollUntilVisible` for items further down, with the `Scrollable` inside `find.byType(ListView).last` (a finder for a heading scrolls away and is disposed). 10 May 2026 (the test "today") is a Sunday, so the calendar strip shows 4 to 17 May.
