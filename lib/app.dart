import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/providers.dart';
import 'data/settings.dart';
import 'router.dart';

const _seedColor = Color(0xFF2E7D5B);

/// The app's look. Light mode uses near-white surfaces and darker secondary
/// text than the default, which read as cream with faint grey text.
ThemeData _theme(Brightness brightness) {
  final base = ColorScheme.fromSeed(
    seedColor: _seedColor,
    brightness: brightness,
  );
  final scheme = brightness == .light
      ? base.copyWith(
          surface: const Color(0xFFFBFCFB),
          surfaceContainerLowest: const Color(0xFFFFFFFF),
          surfaceContainerLow: const Color(0xFFF5F8F6),
          surfaceContainer: const Color(0xFFEFF3F0),
          surfaceContainerHigh: const Color(0xFFE9EEEA),
          surfaceContainerHighest: const Color(0xFFE3E8E4),
          onSurfaceVariant: const Color(0xFF3A4440),
        )
      : base;
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      scrolledUnderElevation: 1,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: scheme.surfaceContainerLow,
    ),
  );
}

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
