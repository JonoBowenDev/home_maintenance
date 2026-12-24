import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/providers.dart';
import 'data/settings.dart';
import 'router.dart';

const _seedColor = Color(0xFF2E7D5B);

ThemeData _theme(Brightness brightness) => ThemeData(
  colorScheme: .fromSeed(seedColor: _seedColor, brightness: brightness),
  inputDecorationTheme: const InputDecorationTheme(
    border: OutlineInputBorder(),
  ),
);

class HomeMaintenanceApp extends ConsumerStatefulWidget {
  const HomeMaintenanceApp({super.key});

  @override
  ConsumerState<HomeMaintenanceApp> createState() => _HomeMaintenanceAppState();
}

class _HomeMaintenanceAppState extends ConsumerState<HomeMaintenanceApp> {
  // Created once: a GoRouter must not be rebuilt in build().
  late final GoRouter _router = createRouter(ref.read(authRepositoryProvider));

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Home Maintenance',
      // The "DEBUG" ribbon covered the top-right corner of every screen.
      debugShowCheckedModeBanner: false,
      theme: _theme(.light),
      darkTheme: _theme(.dark),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: _router,
    );
  }
}

/// Shown when the app was started without Supabase connection details.
class SetupNeededApp extends StatelessWidget {
  const SetupNeededApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Home Maintenance',
      theme: _theme(.light),
      darkTheme: _theme(.dark),
      home: Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: const Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .start,
                children: [
                  Text(
                    'Almost there',
                    style: TextStyle(fontSize: 24, fontWeight: .bold),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'The app needs its Supabase connection details. Copy '
                    'env.example.json to env.json, fill it in, and start the '
                    'app with:\n\n'
                    'flutter run -d chrome --dart-define-from-file=env.json\n\n'
                    'docs/SETUP.md has the full steps.',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
