# Home Maintenance

A web app for tracking the jobs a home needs: repeating jobs, one-offs with a date, and one-offs with no date. It sends a daily reminder email and keeps a permanent history with photos and files.

Built with Flutter (web) and Supabase, with reminder emails sent through Resend. All of these are on free plans.

- [docs/SETUP.md](docs/SETUP.md): how to set up Supabase and Resend and run the app
- [docs/PRODUCT.md](docs/PRODUCT.md): what the app does and why
- [CLAUDE.md](CLAUDE.md): architecture, conventions and gotchas

```sh
flutter run -d chrome --dart-define-from-file=env.json
flutter test
```
