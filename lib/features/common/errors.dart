import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The newest database update. The app needs it to load.
const latestMigration =
    'supabase/migrations/20270101000000_privacy_hardening.sql';

/// Turns an error into a sentence the person can act on.
String friendlyError(Object error) {
  if (error is AuthException) {
    if (error.code == 'invalid_credentials') {
      return 'That email and password don\'t match.';
    }
    return error.message;
  }
  if (error is PostgrestException) {
    return switch (error.code) {
      '23505' => 'That name is already in use.',
      '23503' => 'It is still in use, so it can\'t be removed.',
      '42501' => 'You don\'t have permission to do that. Try signing in again.',
      // A column, table or function the app expects isn't there yet.
      // 23502: a column that can now be empty couldn't be before.
      '23502' ||
      '42703' ||
      '42P01' ||
      '42883' ||
      'PGRST202' ||
      'PGRST204' ||
      'PGRST205' =>
        'The database needs an update. In Supabase, open the SQL Editor and '
            'run $latestMigration (see docs/SETUP.md).',
      _ => error.message,
    };
  }
  if (error is StorageException) return 'Upload failed: ${error.message}';
  if (error is StateError) return error.message;
  final text = error.toString();
  if (text.contains('ClientException') || text.contains('Failed to fetch')) {
    return 'Couldn\'t reach the server. Check your connection and try again.';
  }
  return text;
}

void showErrorSnackBar(BuildContext context, Object error) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(friendlyError(error))));
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
