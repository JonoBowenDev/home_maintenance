import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home_maintenance/app.dart';
import 'package:home_maintenance/domain/local_date.dart';
import 'package:home_maintenance/features/common/quick_actions.dart';
import 'package:home_maintenance/services/download_stub.dart' as download;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

final _today = LocalDate(2026, 5, 10);

Future<FakeBackend> _pumpApp(WidgetTester tester, {Size? size}) async {
  final db = sampleBackend();
  if (size == null) {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
  } else {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
  }
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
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

Finder _tickFor(String name) => find.descendant(
  of: find.ancestor(of: find.text(name), matching: find.byType(ListTile)),
  matching: find.byTooltip('Mark as done'),
);

Future<void> _openRecords(WidgetTester tester) async {
  await tester.tap(find.text('Records').last);
  await tester.pumpAndSettle();
}

/// The message's timer starts once it has slid in, then it slides out.
Future<void> _waitOutUndo(WidgetTester tester) async {
  await tester.pump(undoWindow);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a job ticked off in the list is saved after the Undo window', (
    tester,
  ) async {
    final db = await _pumpApp(tester);
    final before = db.completions.length;

    await tester.tap(_tickFor('Mow lawn'));
    // Let the message slide in.
    await tester.pumpAndSettle();
    expect(find.text('Mow lawn'), findsNothing);
    expect(find.textContaining('Done: Mow lawn'), findsOneWidget);
    // Not recorded until Undo is no longer offered.
    expect(db.completions, hasLength(before));

    await _waitOutUndo(tester);
    expect(db.completions, hasLength(before + 1));
    expect(
      db.jobs.singleWhere((j) => j.id == 'mow').dueDate,
      _today.addDays(14),
    );
  });

  testWidgets('Undo puts a ticked-off job back and records nothing', (
    tester,
  ) async {
    final db = await _pumpApp(tester);
    final before = db.completions.length;

    await tester.tap(_tickFor('Mow lawn'));
    // Let the message slide in.
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.text('Mow lawn'), findsOneWidget);
    await _waitOutUndo(tester);
    expect(db.completions, hasLength(before));
  });

  testWidgets('search finds jobs by name', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.byTooltip('Search').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'gutter');
    await tester.pumpAndSettle();

    expect(find.text('Clean gutters'), findsOneWidget);
    expect(find.text('Mow lawn'), findsNothing);
  });

  testWidgets('a tradesperson can be added under Records', (tester) async {
    final db = await _pumpApp(tester);
    await _openRecords(tester);
    await tester.tap(find.text('Tradespeople'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add tradesperson').first);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Name or business'),
      'Ace Plumbing',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Trade'),
      'Plumber',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add tradesperson'));
    await tester.pumpAndSettle();

    expect(db.contacts.single.name, 'Ace Plumbing');
    expect(find.text('Ace Plumbing'), findsWidgets);
  });

  testWidgets('an appliance can be added under Records', (tester) async {
    final db = await _pumpApp(tester);
    await _openRecords(tester);
    await tester.tap(find.text('Appliances and warranties'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add appliance').first);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Appliance'),
      'Dishwasher',
    );
    await tester.scrollUntilVisible(
      find.widgetWithText(FilledButton, 'Add appliance'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add appliance'));
    await tester.pumpAndSettle();

    expect(db.assets.single.name, 'Dishwasher');
  });

  testWidgets('the maintenance record exports as a PDF', (tester) async {
    await _pumpApp(tester);
    download.lastSavedName = null;
    await _openRecords(tester);
    await tester.tap(find.text('Export maintenance record'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Without photos'));
    for (var i = 0; i < 100 && download.lastSavedName == null; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }

    expect(download.lastSavedName, 'home-maintenance-record-2026-05-10.pdf');
    // Every PDF starts with "%PDF".
    expect(String.fromCharCodes(download.lastSavedBytes!.take(4)), '%PDF');
  });

  testWidgets('common jobs can be added from the starter list', (tester) async {
    final db = await _pumpApp(tester);
    final before = db.jobs.length;
    await _openRecords(tester);
    await tester.tap(find.text('Add common jobs'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(CheckboxListTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add 1 job'));
    await tester.pumpAndSettle();

    expect(db.jobs, hasLength(before + 1));
  });

  testWidgets('on a wide screen a job opens beside the list', (tester) async {
    await _pumpApp(tester, size: const Size(1400, 900));

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Pick a job to see it here'), findsOneWidget);

    await tester.tap(find.text('Clean gutters'));
    await tester.pumpAndSettle();

    expect(find.text('Pick a job to see it here'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Mark as done'), findsOneWidget);
    // The list is still showing beside it.
    expect(find.text('Mow lawn'), findsOneWidget);
  });
}
