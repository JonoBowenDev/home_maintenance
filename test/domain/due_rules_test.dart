import 'package:flutter_test/flutter_test.dart';
import 'package:home_maintenance/domain/due_rules.dart';
import 'package:home_maintenance/domain/local_date.dart';
import 'package:home_maintenance/domain/models.dart';

Job _job(
  String name,
  Schedule schedule, {
  LocalDate? finishedOn,
  DateTime? archivedAt,
}) => Job(
  id: name,
  name: name,
  categoryId: 'outside',
  schedule: schedule,
  finishedOn: finishedOn,
  archivedAt: archivedAt,
);

RepeatingSchedule _every(int n, RepeatUnit unit, LocalDate nextDue) =>
    RepeatingSchedule(interval: RepeatInterval(n, unit), nextDue: nextDue);

void main() {
  group('planCompletion', () {
    test('a repeating job done late is next due one interval after it was '
        'done', () {
      // Gutters due 1 March but cleaned 1 May are next due 1 May next year.
      final gutters = _job(
        'Clean gutters',
        _every(1, RepeatUnit.year, LocalDate(2026, 3, 1)),
      );
      final outcome = planCompletion(gutters, LocalDate(2026, 5, 1));
      expect(outcome, isA<RescheduleOutcome>());
      expect((outcome as RescheduleOutcome).nextDue, LocalDate(2027, 5, 1));
    });

    test('a repeating job done early is counted from the day it was done', () {
      final mow = _job(
        'Mow lawn',
        _every(2, RepeatUnit.week, LocalDate(2026, 5, 15)),
      );
      final outcome = planCompletion(mow, LocalDate(2026, 5, 10));
      expect((outcome as RescheduleOutcome).nextDue, LocalDate(2026, 5, 24));
    });

    test('monthly jobs done on the 31st land on the last day of a short '
        'month', () {
      final job = _job(
        'Clean filter',
        _every(1, RepeatUnit.month, LocalDate(2026, 1, 31)),
      );
      final outcome = planCompletion(job, LocalDate(2026, 1, 31));
      expect((outcome as RescheduleOutcome).nextDue, LocalDate(2026, 2, 28));
    });

    test('daily repeats add days', () {
      final job = _job(
        'Water',
        _every(3, RepeatUnit.day, LocalDate(2026, 1, 1)),
      );
      final outcome = planCompletion(job, LocalDate(2026, 12, 30));
      expect((outcome as RescheduleOutcome).nextDue, LocalDate(2027, 1, 2));
    });

    test('one-off jobs finish on the day they were done', () {
      final leak = _job(
        'Fix water tank overflow leak',
        DatedSchedule(LocalDate(2026, 6, 1)),
      );
      final stairs = _job('Rebuild stairs', const SomedaySchedule());
      final done = LocalDate(2026, 6, 3);
      expect((planCompletion(leak, done) as FinishOutcome).finishedOn, done);
      expect((planCompletion(stairs, done) as FinishOutcome).finishedOn, done);
    });
  });

  group('upcomingSections', () {
    final today = LocalDate(2026, 5, 10);

    test('puts overdue jobs first, then today, then later, soonest first', () {
      final jobs = [
        _job('Later', DatedSchedule(LocalDate(2026, 6, 1))),
        _job('Soon', DatedSchedule(LocalDate(2026, 5, 11))),
        _job('Today', _every(1, RepeatUnit.week, today)),
        _job('Very late', DatedSchedule(LocalDate(2026, 4, 1))),
        _job('Late', DatedSchedule(LocalDate(2026, 5, 9))),
      ];
      final sections = upcomingSections(jobs, today);
      expect(sections.overdue.map((j) => j.name), ['Very late', 'Late']);
      expect(sections.today.map((j) => j.name), ['Today']);
      expect(sections.later.map((j) => j.name), ['Soon', 'Later']);
    });

    test('leaves out undated, finished and archived jobs', () {
      final jobs = [
        _job('Someday', const SomedaySchedule()),
        _job(
          'Finished',
          DatedSchedule(LocalDate(2026, 5, 1)),
          finishedOn: LocalDate(2026, 5, 2),
        ),
        _job(
          'Archived',
          DatedSchedule(LocalDate(2026, 5, 1)),
          archivedAt: DateTime(2026, 5, 2),
        ),
      ];
      expect(upcomingSections(jobs, today).isEmpty, isTrue);
    });
  });

  group('isOverdue', () {
    final today = LocalDate(2026, 5, 10);

    test('only active jobs due before today are overdue', () {
      expect(
        isOverdue(_job('a', DatedSchedule(LocalDate(2026, 5, 9))), today),
        isTrue,
      );
      expect(isOverdue(_job('b', DatedSchedule(today)), today), isFalse);
      expect(isOverdue(_job('c', const SomedaySchedule()), today), isFalse);
      expect(
        isOverdue(
          _job(
            'd',
            DatedSchedule(LocalDate(2026, 5, 1)),
            archivedAt: DateTime(2026, 5, 2),
          ),
          today,
        ),
        isFalse,
      );
    });
  });

  group('describeDue', () {
    final today = LocalDate(2026, 5, 10);

    test('describes dates in plain words', () {
      expect(describeDue(today, today), 'Due today');
      expect(describeDue(today.addDays(1), today), 'Due tomorrow');
      expect(describeDue(today.addDays(-1), today), 'Overdue by 1 day');
      expect(describeDue(today.addDays(-5), today), 'Overdue by 5 days');
      expect(describeDue(today.addDays(4), today), 'Due in 4 days');
      expect(describeDue(today.addDays(10), today), 'Due in 1 week');
      expect(describeDue(today.addDays(21), today), 'Due in 3 weeks');
      expect(describeDue(today.addDays(365), today), 'Due in 12 months');
    });
  });

  group('RepeatInterval', () {
    test('reads naturally', () {
      expect(const RepeatInterval(1, RepeatUnit.year).toString(), 'Every year');
      expect(
        const RepeatInterval(2, RepeatUnit.week).toString(),
        'Every 2 weeks',
      );
    });
  });
}
