# CLAUDE.md

Guidance for Claude Code when working in this repository. Keep it current: when a decision is made or useful context comes up (requirements, architecture, conventions, gotchas), add it to the relevant section below.

## Project overview

**Home Maintenance** — a Flutter app for tracking home maintenance: the things in a home (appliances, systems, structure), the recurring tasks they need, and a history of work done.

Status: freshly scaffolded. `lib/main.dart` is still the default counter demo.

Repository: https://github.com/JonoBowenDev/home_maintenance (private, default branch `main`).

<!-- Add: goals, target users, core features, MVP scope. Planning lives in the "home maintenance app" Claude Project; copy decisions that matter for code here. -->

## Requirements & features

<!-- Add feature requirements as they are decided. -->

## Architecture

<!-- Add: state management, persistence/storage, navigation, folder structure. -->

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

<!-- Add: naming, file layout, testing expectations, commit style. -->

## Notes & gotchas

<!-- Add anything non-obvious learned while working on the project. -->
