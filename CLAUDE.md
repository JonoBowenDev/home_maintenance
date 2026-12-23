# CLAUDE.md

Guidance for Claude Code when working in this repository. Keep it current: when a decision is made or useful context comes up (requirements, architecture, conventions, gotchas), add it to the relevant section below.

## Project overview

**Home Maintenance** is a Flutter web app for tracking the jobs a home needs, organised by room, with reminders and a history of work done.

Status: freshly scaffolded. `lib/main.dart` is still the default counter demo.

Repository: https://github.com/JonoBowenDev/home_maintenance (private, default branch `main`).

Goal: replace Todoist for Jonathan's home jobs. Keep them separate from other tasks, say when each is due again, and keep photos and files with each job. Single user for now.

**Read `docs/PRODUCT.md` before building or changing a feature.** It has the full behaviour, screens, sample jobs and open questions. Items marked "(proposed)" there or here are not confirmed: check with Jonathan before building on one, then remove the mark.

## Requirements & features

- Three kinds of job: repeating, one-off with a due date, and one-off with no date.
- Every job belongs to one room.
- A repeating job is next due one interval after the day it was **done**, never the day it was scheduled.
- One notification on the due date. Jobs with no date never notify.
- Photos and files can be attached to jobs that are to do and jobs that are done.
- Upcoming dates are shown as a list. Do not build a calendar view.
- Web app first. Design for phone size (iPhone Safari) and make it work on a computer too.
- Not in the first version: sharing, native apps.

## Architecture

All proposed. None of these packages are installed yet.

- **Backend:** Supabase through `supabase_flutter`, for the database, sign-in, and photo and file storage.
- **Access rules:** turn on row level security for every table and keep the storage bucket private, so only the signed-in owner can read their data. Never put the service role key in the app.
- **Photos and files:** stored in the bucket. The database stores the file path, not the contents.
- **State:** `flutter_riverpod`, with screens watching repositories.
- **Notifications:** not in the first version. Later, a daily server job sends web push.
- **Folders:** `lib/data/` (repositories), `lib/domain/` (models, due-date rules), `lib/features/<name>/` (screens), `lib/services/` (files).

Rules for data:

- Use UUIDs for ids, not auto-incrementing numbers.
- Store the owner's user id and created and updated times on every record.
- Screens go through repositories and never call Supabase directly.

## Tech stack

- Flutter 3.50 (stable), Dart SDK `^3.14.3`
- Material widgets come from the `material_ui` package: import `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`.
- Dart dot-shorthand syntax is in use (e.g. `.fromSeed(...)`, `mainAxisAlignment: .center`).
- Lints: `flutter_lints` (see `analysis_options.yaml`).
- Platforms scaffolded: Android, iOS, web, Windows, macOS, Linux.

## Commands

```sh
flutter pub get          # install dependencies
flutter run -d chrome    # run the web app
flutter build web        # production build
flutter analyze          # static analysis / lints
flutter test             # run tests
dart format .            # format code
```

## Conventions

- Keep due-date rules in plain Dart in `lib/domain/`, with no Flutter imports, and unit test them. Cover jobs done late, jobs done early, and month ends (31 January plus one month).
- Due dates are calendar dates with no time of day. Don't use UTC timestamps for them.
- Pass "today" in as a parameter rather than calling `DateTime.now()` inside the rules.
- Run `dart format .`, `flutter analyze` and `flutter test` before finishing a change.
- This is Jonathan's first app with Claude Code: explain steps plainly, and say why when adding a package.

## Notes & gotchas

- Avoid packages that don't support web, and don't use `dart:io` for files.
- A web app can't schedule its own notifications while closed. It needs a server to send web push, and on iPhone the site must be added to the Home Screen.
- Safari can delete data a site keeps in the browser after 7 days of browser use without a visit, so never keep the only copy of anything there.
- Supabase's free plan pauses a project after a week without use.
- `test/widget_test.dart` tests the counter demo. Replace it when the demo goes.
