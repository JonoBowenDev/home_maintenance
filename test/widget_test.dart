import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home_maintenance/app.dart';
import 'package:home_maintenance/domain/local_date.dart';
import 'package:home_maintenance/domain/models.dart';
import 'package:home_maintenance/features/common/async_views.dart';
import 'package:home_maintenance/features/upcoming/calendar_strip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

final _today = LocalDate(2026, 5, 10);

Future<FakeBackend> _pumpApp(
  WidgetTester tester, {
  FakeBackend? backend,
  Size? size,
  Map<String, Object> savedPreferences = const {},
}) async {
  final db = backend ?? sampleBackend();
  // A phone-sized window, the main way the app is used.
  tester.view.physicalSize = size ?? const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(savedPreferences);
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: db.overrides(today: _today, preferences: preferences),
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

    expect(find.widgetWithText(SectionHeader, 'Overdue'), findsOneWidget);
    expect(find.text('Clean gutters'), findsOneWidget);
    // On a phone the due date is in the line under the name.
    expect(find.textContaining('Overdue by 70 days'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Fix water tank overflow leak'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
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

  testWidgets('Anytime lists undated jobs by category, without repeating '
      'their kind', (tester) async {
    await _pumpApp(tester);

    await tester.tap(find.text('Anytime').last);
    await tester.pumpAndSettle();

    expect(find.text('Rebuild stairs'), findsOneWidget);
    expect(find.text('Add shower door handle'), findsOneWidget);
    // Most urgent first, each with its category.
    expect(find.textContaining('Bathroom'), findsOneWidget);
    expect(find.text('Mow lawn'), findsNothing);
    // Said once at the top, not on every job.
    expect(
      find.textContaining('One-off jobs with no due date'),
      findsOneWidget,
    );
    expect(find.text('One-off, any time'), findsNothing);
  });

  testWidgets('marking a late repeating job done counts from the day done', (
    tester,
  ) async {
    final db = await _pumpApp(tester);

    await tester.tap(find.text('Clean gutters'));
    await tester.pumpAndSettle();
    expect(find.text('Not done yet.'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Mark as done'));
    await tester.pumpAndSettle();
    expect(find.text('Next due Mon 10 May 2027'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Notes (optional)'),
      'Used the ladder',
    );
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

    await tester.scrollUntilVisible(
      find.text('Fix water tank overflow leak'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // Bring it clear of the bottom navigation bar before tapping.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fix water tank overflow leak'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Mark as done'));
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
    await tester.scrollUntilVisible(
      find.widgetWithText(FilledButton, 'Add job'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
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
    await tester.tap(find.byTooltip('Delete category'));
    await tester.pumpAndSettle();

    expect(find.text('Can\'t delete yet'), findsOneWidget);
    expect(db.categories.any((c) => c.id == 'bathroom'), isTrue);
  });

  testWidgets('adding a someday job after visiting another tab keeps it on '
      'Anytime', (tester) async {
    // Upcoming is built first, so its Add job button stays alive in the
    // background while Anytime is open. Two buttons used to share one hero
    // tag, which threw during the page transition.
    final db = FakeBackend(); // Starts empty, like a new account.
    await _pumpApp(tester, backend: db);

    await tester.tap(find.text('Anytime').last);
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

    // Back from the new job to the list, then tap Anytime again.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Anytime').last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Rebuild stairs'), findsOneWidget);
    expect(find.textContaining('Outside'), findsOneWidget);
  });

  testWidgets('archiving asks first, and Restore brings the job back', (
    tester,
  ) async {
    final db = await _pumpApp(tester);
    bool archived() => db.jobs.singleWhere((j) => j.id == 'mow').isArchived;

    await tester.tap(find.text('Mow lawn'));
    await tester.pumpAndSettle();

    // The buttons sit by the job's details, not in a hidden menu.
    expect(find.byIcon(Icons.more_vert), findsNothing);

    // Cancelling leaves it alone.
    await tester.tap(find.widgetWithText(OutlinedButton, 'Archive'));
    await tester.pumpAndSettle();
    expect(find.text('Archive Mow lawn?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(archived(), isFalse);

    // Confirming archives it.
    await tester.tap(find.widgetWithText(OutlinedButton, 'Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Archive'));
    await tester.pumpAndSettle();
    expect(archived(), isTrue);

    // The archived banner has Restore right in it; no confirmation needed.
    await tester.tap(find.widgetWithText(FilledButton, 'Restore'));
    await tester.pumpAndSettle();
    expect(archived(), isFalse);
  });

  testWidgets('the Done panel can be cancelled with a button', (tester) async {
    final db = await _pumpApp(tester);

    await tester.tap(find.text('Mow lawn'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Mark as done'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close'), findsNothing);
    expect(db.completions, isEmpty);

    // The close button in the corner does the same.
    await tester.tap(find.widgetWithText(FilledButton, 'Mark as done'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close'), findsNothing);
    expect(db.completions, isEmpty);
  });

  testWidgets('Mark as done sits with the job\'s details, not in a corner', (
    tester,
  ) async {
    await _pumpApp(tester);
    await tester.tap(find.text('Mow lawn'));
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsNothing);
    final done = tester.getTopLeft(
      find.widgetWithText(FilledButton, 'Mark as done'),
    );
    final edit = tester.getTopLeft(find.widgetWithText(OutlinedButton, 'Edit'));
    final files = tester.getTopLeft(find.text('Photos and files'));
    expect(done.dy < edit.dy, isTrue); // Above the other actions.
    expect(done.dy < files.dy, isTrue); // Above the photos and history.
  });

  testWidgets('a job can be moved to another category from its chip', (
    tester,
  ) async {
    final db = await _pumpApp(tester);
    await tester.tap(find.text('Mow lawn'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Move to another category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bathroom').last);
    await tester.pumpAndSettle();

    final mow = db.jobs.singleWhere((j) => j.name == 'Mow lawn');
    expect(mow.categoryId, 'bathroom');
    expect(find.text('Moved to Bathroom.'), findsOneWidget);
    // Moving doesn't touch the due date or add history.
    expect(mow.dueDate, _today);
    expect(db.completions, isEmpty);
  });

  testWidgets('a category\'s icon can be picked, and set back to automatic', (
    tester,
  ) async {
    final db = await _pumpApp(tester);
    await tester.tap(find.text('Categories').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bathroom'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithIcon(IconButton, Icons.interests_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'pool');
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.pool));
    await tester.pumpAndSettle();

    expect(
      db.categories.singleWhere((c) => c.id == 'bathroom').iconKey,
      'pool',
    );
    expect(find.byIcon(Icons.pool), findsOneWidget);

    await tester.tap(find.widgetWithIcon(IconButton, Icons.interests_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Automatic'));
    await tester.pumpAndSettle();
    expect(
      db.categories.singleWhere((c) => c.id == 'bathroom').iconKey,
      isNull,
    );
    expect(find.byIcon(Icons.shower), findsOneWidget);
  });

  testWidgets('tapping a day on the calendar shows only that day\'s jobs', (
    tester,
  ) async {
    await _pumpApp(tester);

    // Today (Sunday 10 May) has Mow lawn; the leak is due on the 20th, in
    // the next fortnight.
    expect(find.text('May 2026'), findsOneWidget);
    await tester.tap(find.byTooltip('Next two weeks'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(CalendarStrip),
        matching: find.text('20'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Due Wed 20 May 2026'), findsOneWidget);
    expect(find.text('Fix water tank overflow leak'), findsOneWidget);
    expect(find.text('Mow lawn'), findsNothing);

    await tester.tap(find.text('Show all'));
    await tester.pumpAndSettle();
    expect(find.text('Mow lawn'), findsOneWidget);
  });

  testWidgets('light or dark mode can be chosen and is remembered', (
    tester,
  ) async {
    await _pumpApp(tester, savedPreferences: {'theme_mode': 'dark'});
    MaterialApp app() => tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app().themeMode, ThemeMode.dark);
    expect(app().debugShowCheckedModeBanner, isFalse);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();

    expect(app().themeMode, ThemeMode.light);
    final saved = await SharedPreferences.getInstance();
    expect(saved.getString('theme_mode'), 'light');
  });

  testWidgets('the sample job comes with history, photos and a PDF', (
    tester,
  ) async {
    final db = await _pumpApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Add sample job'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Add sample job'));
    // Drawing the sample photos is real async work, outside fake time, so
    // let real time pass until the job has all four of its files.
    for (var i = 0; i < 100 && db.attachments.length < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();

    final job = db.jobs.singleWhere((j) => j.name.contains('(sample)'));
    // Filed under the existing outdoor category, not a new one.
    expect(job.categoryId, 'outside');
    expect(db.completions.where((c) => c.jobId == job.id), hasLength(3));
    // Next due one year after the latest service, 6 months ago.
    expect(job.dueDate, _today.addMonths(-6).addYears(1));
    final files = db.attachments.where((a) => a.jobId == job.id).toList();
    expect(files.where((a) => a.isImage), hasLength(3));
    expect(
      files.where((a) => a.contentType == 'application/pdf'),
      hasLength(1),
    );
    // It opens the new job.
    expect(find.text('Service hot water system (sample)'), findsWidgets);
  });

  testWidgets('categories show an icon that matches their name', (
    tester,
  ) async {
    await _pumpApp(tester);
    await tester.tap(find.text('Categories').last);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.shower), findsOneWidget); // Bathroom
    expect(find.byIcon(Icons.house), findsOneWidget); // Outside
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
