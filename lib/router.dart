import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/repositories.dart';
import 'features/auth/sign_in_screen.dart';
import 'features/categories/categories_screen.dart';
import 'features/categories/category_screen.dart';
import 'features/history/history_screen.dart';
import 'features/jobs/job_form_screen.dart';
import 'features/jobs/job_screen.dart';
import 'features/shell/home_shell.dart';
import 'features/anytime/anytime_screen.dart';
import 'features/records/appliances.dart';
import 'features/records/records_screen.dart';
import 'features/records/tradespeople.dart';
import 'features/search/search_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/starter/starter_jobs_screen.dart';
import 'features/upcoming/upcoming_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

/// Tells the router to re-check sign-in whenever it changes.
class _AuthChanges extends ChangeNotifier {
  _AuthChanges(Stream<bool> changes) {
    _subscription = changes.listen((_) => notifyListeners());
  }

  late final StreamSubscription<bool> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

/// Where to go after signing in. `from` comes from the web address, which
/// anyone can write a link to, so only a page inside this app is accepted.
String safeReturnPath(String? from) {
  final uri = from == null ? null : Uri.tryParse(from);
  final isInApp =
      uri != null &&
      !uri.hasScheme &&
      !uri.hasAuthority &&
      uri.path.startsWith('/') &&
      !from!.contains(r'\') &&
      uri.path != '/sign-in';
  return isInApp ? from : '/';
}

GoRouter createRouter(AuthRepository auth) {
  final authChanges = _AuthChanges(auth.signedInChanges);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    refreshListenable: authChanges,
    redirect: (context, state) {
      final atSignIn = state.matchedLocation == '/sign-in';
      if (!auth.isSignedIn) {
        if (atSignIn) return null;
        // Remember where they were going, such as a job linked from an email.
        final from = state.uri.toString();
        return from == '/'
            ? '/sign-in'
            : '/sign-in?from=${Uri.encodeComponent(from)}';
      }
      if (atSignIn) return safeReturnPath(state.uri.queryParameters['from']);
      return null;
    },
    routes: [
      GoRoute(
        path: '/sign-in',
        builder: (context, state) => const SignInScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const UpcomingScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/anytime',
                builder: (context, state) => const AnytimeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/categories',
                builder: (context, state) => const CategoriesScreen(),
                routes: [
                  GoRoute(
                    path: ':categoryId',
                    builder: (context, state) => CategoryScreen(
                      categoryId: state.pathParameters['categoryId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/history',
                builder: (context, state) => const HistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/records',
                builder: (context, state) => const RecordsScreen(),
                routes: [
                  GoRoute(
                    path: 'appliances',
                    builder: (context, state) => const AppliancesScreen(),
                    routes: [
                      GoRoute(
                        path: 'new',
                        builder: (context, state) =>
                            const ApplianceFormScreen(),
                      ),
                      GoRoute(
                        path: ':assetId',
                        builder: (context, state) => ApplianceScreen(
                          assetId: state.pathParameters['assetId']!,
                        ),
                        routes: [
                          GoRoute(
                            path: 'edit',
                            builder: (context, state) => ApplianceFormScreen(
                              assetId: state.pathParameters['assetId'],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'tradespeople',
                    builder: (context, state) => const TradespeopleScreen(),
                    routes: [
                      GoRoute(
                        path: 'new',
                        builder: (context, state) =>
                            const TradespersonFormScreen(),
                      ),
                      GoRoute(
                        path: ':contactId',
                        builder: (context, state) => TradespersonScreen(
                          contactId: state.pathParameters['contactId']!,
                        ),
                        routes: [
                          GoRoute(
                            path: 'edit',
                            builder: (context, state) => TradespersonFormScreen(
                              contactId: state.pathParameters['contactId'],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/search',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: '/starter-jobs',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const StarterJobsScreen(),
      ),
      // Job screens cover the whole window, above the navigation bar.
      GoRoute(
        path: '/jobs/new',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => JobFormScreen(
          initialCategoryId: state.uri.queryParameters['categoryId'],
          initialKind: state.uri.queryParameters['kind'],
          initialAssetId: state.uri.queryParameters['assetId'],
        ),
      ),
      GoRoute(
        path: '/jobs/:jobId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            JobScreen(jobId: state.pathParameters['jobId']!),
        routes: [
          GoRoute(
            path: 'edit',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) =>
                JobFormScreen(jobId: state.pathParameters['jobId']),
          ),
        ],
      ),
    ],
  );
}
