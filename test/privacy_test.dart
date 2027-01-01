import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home_maintenance/app.dart';
import 'package:home_maintenance/domain/local_date.dart';
import 'package:home_maintenance/router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

Future<FakeBackend> _openSettings(WidgetTester tester) async {
  final db = sampleBackend();
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: db.overrides(
        today: LocalDate(2026, 5, 10),
        preferences: preferences,
      ),
      child: const HomeMaintenanceApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Settings'));
  await tester.pumpAndSettle();
  return db;
}

Future<void> _scrollAndTap(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(
    find.text(text),
    200,
    scrollable: find
        .descendant(
          of: find.byType(ListView).last,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  test('after signing in, only pages inside the app are opened', () {
    expect(safeReturnPath('/jobs/123'), '/jobs/123');
    expect(safeReturnPath('/jobs/new?kind=someday'), '/jobs/new?kind=someday');
    for (final bad in [
      null,
      '',
      'https://evil.example/',
      '//evil.example/',
      r'/\evil.example',
      'javascript:alert(1)',
      'jobs',
      '/sign-in?from=/sign-in',
    ]) {
      expect(safeReturnPath(bad), '/', reason: '$bad');
    }
  });

  testWidgets('the calendar link exists only while the feed is on', (
    tester,
  ) async {
    final db = await _openSettings(tester);
    expect(find.textContaining('calendar-feed?token='), findsNothing);

    await _scrollAndTap(tester, 'Turn on calendar feed');
    expect(db.settings.calendarToken, isNotNull);
    expect(find.textContaining('calendar-feed?token='), findsOneWidget);

    await _scrollAndTap(tester, 'Turn off');
    expect(db.settings.calendarToken, isNull);
    expect(find.textContaining('calendar-feed?token='), findsNothing);
  });

  testWidgets('can sign out every device', (tester) async {
    final db = await _openSettings(tester);
    await _scrollAndTap(tester, 'Sign out everywhere');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();

    expect(db.auth.signedOutEverywhere, isTrue);
    expect(find.text('Sign in'), findsOneWidget);
  });
}
