import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home_maintenance/app.dart';
import 'package:home_maintenance/domain/local_date.dart';
import 'package:home_maintenance/domain/models.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

final _today = LocalDate(2026, 5, 10);

Future<FakeBackend> _pumpApp(
  WidgetTester tester, {
  FakeBackend? backend,
}) async {
  final db = backend ?? sampleBackend();
  // A phone-sized window, the main way the app is used.
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: db.overrides(today: _today),
      child: const HomeMaintenanceApp(),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

void main() {
  testWidgets('Upcoming lists overdue jobs first, then today, then later', (
    tester,
  ) async {
    await _pumpApp(tester);

    expect(find.text('Overdue'), findsOneWidget);
    expect(find.text('Clean gutters'), findsOneWidget);
    expect(find.text('Overdue by 70 days'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Mow lawn'), findsOneWidget);
    expect(find.text('Coming up'), findsOneWidget);
    expect(find.text('Fix water tank overflow leak'), findsOneWidget);
    // Jobs with no date stay off this screen.
    expect(find.text('Rebuild stairs'), findsNothing);

    final gutters = tester.getTopLeft(find.text('Clean gutters')).dy;
    final mow = tester.getTopLeft(find.text('Mow lawn')).dy;
    final leak = tester
        .getTopLeft(find.text('Fix water tank overflow leak'))
        .dy;
    expect(gutters < mow && mow < leak, isTrue);
  });

  testWidgets('Someday lists undated jobs by category', (tester) async {
    await _pumpApp(tester);

    await tester.tap(find.text('Someday').last);
    await tester.pumpAndSettle();

    expect(find.text('Rebuild stairs'), findsOneWidget);
    expect(find.text('Add shower door handle'), findsOneWidget);
    expect(find.text('Bathroom'), findsOneWidget);
    expect(find.text('Mow lawn'), findsNothing);
  });

  testWidgets('marking a late repeating job done counts from the day done', (
    tester,
  ) async {
    final db = await _pumpApp(tester);

    await tester.tap(find.text('Clean gutters'));
    await tester.pumpAndSettle();
    expect(find.text('Not done yet.'), findsOneWidget);

    await tester.tap(find.widgetWithText(FloatingActionButton, 'Done'));
    await tester.pumpAndSettle();
    expect(find.text('Next due Mon 10 May 2027'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'Used the ladder');
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();

    final gutters = db.jobs.singleWhere((j) => j.id == 'gutters');
    expect(gutters.dueDate, LocalDate(2027, 5, 10));
    expect(db.completions.single.notes, 'Used the ladder');
    // The job screen now shows it in the timeline.
    expect(find.text('Used the ladder'), findsOneWidget);
    expect(find.text('Not done yet.'), findsNothing);
  });

  testWidgets('a finished one-off job leaves the lists but stays in History', (
    tester,
  ) async {
    final db = await _pumpApp(tester);

    await tester.tap(find.text('Fix water tank overflow leak'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FloatingActionButton, 'Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();

    expect(db.jobs.singleWhere((j) => j.id == 'leak').finishedOn, _today);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Fix water tank overflow leak'), findsNothing);

    await tester.tap(find.text('History').last);
    await tester.pumpAndSettle();
    expect(find.text('Fix water tank overflow leak'), findsOneWidget);
  });

  testWidgets('adds a repeating job in a new category', (tester) async {
    final db = await _pumpApp(tester);

    await tester.tap(find.text('Add job'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Vacuum');
    await tester.tap(find.byTooltip('New category'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Inside');
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Repeats'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Add job'));
    await tester.pumpAndSettle();

    final vacuum = db.jobs.singleWhere((j) => j.name == 'Vacuum');
    expect(
      db.categories.singleWhere((c) => c.id == vacuum.categoryId).name,
      'Inside',
    );
    expect(
      (vacuum.schedule as RepeatingSchedule).interval,
      const RepeatInterval(1, RepeatUnit.week),
    );
    // It opens the new job.
    expect(find.text('Every week'), findsOneWidget);
  });

  testWidgets('a category with jobs cannot be deleted', (tester) async {
    final db = await _pumpApp(tester);

    await tester.tap(find.text('Categories').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bathroom'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Can\'t delete yet'), findsOneWidget);
    expect(db.categories.any((c) => c.id == 'bathroom'), isTrue);
  });

  testWidgets('adding a someday job after visiting another tab keeps it on '
      'Someday', (tester) async {
    // Upcoming is built first, so its Add job button stays alive in the
    // background while Someday is open. Two buttons used to share one hero
    // tag, which threw during the page transition.
    final db = FakeBackend(); // Starts empty, like a new account.
    await _pumpApp(tester, backend: db);

    await tester.tap(find.text('Someday').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add job'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.enterText(find.byType(TextFormField).first, 'Rebuild stairs');
    await tester.tap(find.byTooltip('New category'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Outside');
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Add job'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(db.jobs.single.schedule, isA<SomedaySchedule>());

    // Back from the new job to the list, then tap Someday again.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Someday').last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Rebuild stairs'), findsOneWidget);
    expect(find.text('Outside'), findsOneWidget);
  });

  testWidgets('archiving asks first, and Restore brings the job back', (
    tester,
  ) async {
    final db = await _pumpApp(tester);
    bool archived() => db.jobs.singleWhere((j) => j.id == 'mow').isArchived;

    await tester.tap(find.text('Mow lawn'));
    await tester.pumpAndSettle();

    // Cancelling leaves it alone.
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.text('Archive Mow lawn?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(archived(), isFalse);

    // Confirming archives it.
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Archive'));
    await tester.pumpAndSettle();
    expect(archived(), isTrue);

    // Restoring needs no confirmation.
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(archived(), isFalse);
  });

  testWidgets('shows sign-in when signed out', (tester) async {
    final db = sampleBackend()..auth.signedIn = false;
    await _pumpApp(tester, backend: db);

    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Upcoming'), findsNothing);
  });

  testWidgets('explains what to do when not configured', (tester) async {
    await tester.pumpWidget(const SetupNeededApp());
    expect(find.text('Almost there'), findsOneWidget);
  });
}
