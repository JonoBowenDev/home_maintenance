import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'data/providers.dart';
import 'data/settings.dart';
import 'data/supabase_repositories.dart';

/// Connection details come from `--dart-define-from-file=env.json` (see
/// env.example.json and docs/SETUP.md). The publishable key is safe in the
/// browser: row level security decides what it can reach.
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Web addresses like /jobs/123 rather than /#/jobs/123, so links in
  // reminder emails can open a job directly.
  usePathUrlStrategy();

  if (_supabaseUrl.isEmpty || _supabaseKey.isEmpty) {
    runApp(const SetupNeededApp());
    return;
  }

  await Supabase.initialize(url: _supabaseUrl, publishableKey: _supabaseKey);
  final client = Supabase.instance.client;
  final preferences = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        authRepositoryProvider.overrideWithValue(
          SupabaseAuthRepository(client),
        ),
        categoryRepositoryProvider.overrideWithValue(
          SupabaseCategoryRepository(client),
        ),
        jobRepositoryProvider.overrideWithValue(SupabaseJobRepository(client)),
        attachmentRepositoryProvider.overrideWithValue(
          SupabaseAttachmentRepository(client),
        ),
        assetRepositoryProvider.overrideWithValue(
          SupabaseAssetRepository(client),
        ),
        contactRepositoryProvider.overrideWithValue(
          SupabaseContactRepository(client),
        ),
        userSettingsRepositoryProvider.overrideWithValue(
          SupabaseUserSettingsRepository(client, supabaseUrl: _supabaseUrl),
        ),
      ],
      child: const HomeMaintenanceApp(),
    ),
  );
}
