# CLAUDE.md

Guidance for Claude Code when working in this repository. Keep it current: when a decision is made or useful context comes up (requirements, architecture, conventions, gotchas), add it to the relevant section below.

## Project overview

**Home Maintenance** is a Flutter app for tracking the jobs a home needs, organised by room, with reminders and a history of work done.

Status: freshly scaffolded. `lib/main.dart` is still the default counter demo.

Repository: https://github.com/JonoBowenDev/home_maintenance (private, default branch `main`).

Goal: replace Todoist for Jonathan's home jobs. Keep them separate from other tasks, say when each is due again, and keep photos and files with each job. Single user for now; sign-in comes later.

**Read `docs/PRODUCT.md` before building or changing a feature.** It has the full behaviour, screens, sample jobs and open questions. Items marked "(proposed)" there or here are not confirmed: check with Jonathan before building on one, then remove the mark.

## Requirements & features

- Three kinds of job: repeating, one-off with a due date, and one-off with no date.
- Every job belongs to one room.
- A repeating job is next due one interval after the day it was **done**, never the day it was scheduled.
- One notification on the due date. Jobs with no date never notify.
- Photos and files can be attached to jobs that are to do and jobs that are done.
- Upcoming dates are shown as a list. Do not build a calendar view.
- Not in the first version: sign-in, syncing, sharing.

## Architecture

All proposed. None of these packages are installed yet.

- **Storage:** on the device, in SQLite through `drift`. No server.
- **Photos and files:** copied into the app's own documents folder. The database stores the relative file name, not the full path or the contents.
- **State:** `flutter_riverpod`, with screens watching `drift` streams.
- **Notifications:** `flutter_local_notifications`, scheduled on the device.
- **Folders:** `lib/data/` (database, repositories), `lib/domain/` (models, due-date rules), `lib/features/<name>/` (screens), `lib/services/` (notifications, files).

To keep sign-in possible later:

- Use UUIDs for ids, not auto-incrementing numbers.
- Store created and updated times on every record.
- Screens go through repositories and never touch the database directly.

## Tech stack

- Flutter 3.50 (stable), Dart SDK `^3.14.3`
- Material widgets come from the `material_ui` package: import `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`.
- Dart dot-shorthand syntax is in use (e.g. `.fromSeed(...)`, `mainAxisAlignment: .center`).
- Lints: `flutter_lints` (see `analysis_options.yaml`).
- Platforms scaffolded: Android, iOS, web, Windows, macOS, Linux.

## Commands

```sh
flutter pub get          # install dependencies
flutter run              # run the app (add -d <device>, e.g. -d windows, -d chrome)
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

- iOS keeps at most 64 scheduled notifications per app, so schedule only the soonest ones and refresh the list when the app opens.
- Reschedule or cancel a job's notification whenever it is finished, edited or deleted.
- The target phone is an iPhone, but development is on Windows, and building for iPhone needs a Mac or a cloud Mac build service. (proposed) Test day to day on an Android emulator, so keep every feature working on both.
- `test/widget_test.dart` tests the counter demo. Replace it when the demo goes.
