import 'package:flutter_test/flutter_test.dart';
import 'package:home_maintenance/domain/due_rules.dart';
import 'package:home_maintenance/domain/local_date.dart';
import 'package:home_maintenance/domain/models.dart';
import 'package:home_maintenance/domain/starter_jobs.dart';

Job _job(Schedule schedule, {Priority priority = Priority.normal}) => Job(
  id: 'j',
  name: 'Job',
  categoryId: 'c',
  schedule: schedule,
  priority: priority,
);

SeasonalSchedule _season(List<int> months, LocalDate nextDue) =>
    SeasonalSchedule(months: months, nextDue: nextDue);

Completion _done(LocalDate on, {double? cost}) => Completion(
  id: on.toString(),
  jobId: 'j',
  doneOn: on,
  createdAt: DateTime(2026),
  cost: cost,
);

void main() {
  group('seasonal jobs', () {
    test('months are sorted with no repeats', () {
      expect(_season([10, 4, 10], LocalDate(2026, 4, 1)).months, [4, 10]);
    });

    test('done in its month, it is next due in the next listed month', () {
      final job = _job(_season([4, 10], LocalDate(2026, 4, 1)));
      final outcome = planCompletion(job, LocalDate(2026, 4, 12));
      expect((outcome as RescheduleOutcome).nextDue, LocalDate(2026, 10, 1));
    });

    test('done early, it does not come straight back', () {
      // October's job done in late September moves to April, not October.
      final job = _job(_season([4, 10], LocalDate(2026, 10, 1)));
      final outcome = planCompletion(job, LocalDate(2026, 9, 25));
      expect((outcome as RescheduleOutcome).nextDue, LocalDate(2027, 4, 1));
    });

    test('done late, it moves past the day it was done', () {
      final job = _job(_season([4, 10], LocalDate(2026, 4, 1)));
      final outcome = planCompletion(job, LocalDate(2026, 11, 3));
      expect((outcome as RescheduleOutcome).nextDue, LocalDate(2027, 4, 1));
    });

    test('a single month wraps to next year', () {
      final job = _job(_season([3], LocalDate(2026, 3, 1)));
      final outcome = planCompletion(job, LocalDate(2026, 3, 20));
      expect((outcome as RescheduleOutcome).nextDue, LocalDate(2027, 3, 1));
    });

    test('is overdue only after its month ends', () {
      final job = _job(_season([4], LocalDate(2026, 4, 1)));
      expect(isOverdue(job, LocalDate(2026, 4, 30)), isFalse);
      expect(isDueNow(job, LocalDate(2026, 4, 30)), isTrue);
      expect(isOverdue(job, LocalDate(2026, 5, 1)), isTrue);
    });

    test('a new job is due this month if it is one of its months', () {
      expect(
        firstSeasonDue([5, 11], LocalDate(2026, 5, 10)),
        LocalDate(2026, 5, 1),
      );
      expect(
        firstSeasonDue([2], LocalDate(2026, 5, 10)),
        LocalDate(2027, 2, 1),
      );
    });

    test('describes its timing in words', () {
      final job = _job(_season([4, 10], LocalDate(2026, 10, 1)));
      expect(describeSchedule(job.schedule), 'Every April and October');
      expect(describeJobDue(job, LocalDate(2026, 5, 10)), 'Due in October');
      expect(describeJobDue(job, LocalDate(2026, 10, 3)), 'Due this month');
      expect(
        describeJobDue(job, LocalDate(2026, 11, 3)),
        'Overdue since October',
      );
    });
  });

  group('pushing a job back', () {
    final today = LocalDate(2026, 5, 10);

    test('counts from the due date when it is not yet due', () {
      final job = _job(DatedSchedule(LocalDate(2026, 5, 20)));
      expect(snoozedDue(job, Snooze.week, today), LocalDate(2026, 5, 27));
      expect(snoozedDue(job, Snooze.month, today), LocalDate(2026, 6, 20));
    });

    test('counts from today when it is overdue', () {
      final job = _job(DatedSchedule(LocalDate(2026, 3, 1)));
      expect(snoozedDue(job, Snooze.twoWeeks, today), LocalDate(2026, 5, 24));
    });

    test('does nothing for a job with no date', () {
      expect(
        snoozedDue(_job(const SomedaySchedule()), Snooze.week, today),
        isNull,
      );
    });
  });

  test('the summary counts overdue, this week, and this year', () {
    final today = LocalDate(2026, 5, 10);
    final jobs = [
      _job(DatedSchedule(LocalDate(2026, 5, 1))), // overdue
      _job(DatedSchedule(LocalDate(2026, 5, 10))), // today
      _job(DatedSchedule(LocalDate(2026, 5, 16))), // this week
      _job(DatedSchedule(LocalDate(2026, 5, 17))), // next week
      _job(const SomedaySchedule()),
    ];
    final summary = summarise(jobs, [
      _done(LocalDate(2026, 2, 1), cost: 120),
      _done(LocalDate(2026, 4, 1), cost: 89.5),
      _done(LocalDate(2026, 4, 2)),
      _done(LocalDate(2025, 12, 1), cost: 1000),
    ], today);
    expect(summary.overdue, 1);
    expect(summary.dueThisWeek, 2);
    expect(summary.doneThisYear, 3);
    expect(summary.spentThisYear, 209.5);
  });

  test('urgent jobs sort first', () {
    final urgent = _job(const SomedaySchedule(), priority: Priority.urgent);
    final normal = _job(const SomedaySchedule());
    expect(([normal, urgent]..sort(compareByPriority)).first, urgent);
  });

  test('money is shown in dollars, with cents only when there are some', () {
    expect(formatMoney(0), r'$0');
    expect(formatMoney(1250), r'$1,250');
    expect(formatMoney(89.5), r'$89.50');
    expect(formatMoney(1234567.891), r'$1,234,567.89');
  });

  group('tidying job names', () {
    test('lowers capitalised words after the first', () {
      expect(toSentenceCase('Rebuild Rear Stairs'), 'Rebuild rear stairs');
    });

    test('leaves capitals and brand names alone', () {
      expect(toSentenceCase('Service HWS and BBQ'), isNull);
      expect(toSentenceCase('Clean iPhone Case'), 'Clean iPhone case');
    });

    test('says when there is nothing to change', () {
      expect(toSentenceCase('Mow lawn'), isNull);
    });
  });

  group('starter jobs', () {
    test('every job has a timing and a unique name', () {
      final names = starterJobs.map((j) => j.name).toList();
      expect(names.toSet(), hasLength(names.length));
      for (final job in starterJobs) {
        expect(job.timing, isNotEmpty);
        expect(toSentenceCase(job.name), isNull, reason: job.name);
      }
    });

    test('repeating ones are first due in a week, seasonal ones in season', () {
      final today = LocalDate(2026, 5, 10);
      for (final job in starterJobs) {
        final schedule = job.scheduleFrom(today);
        switch (schedule) {
          case RepeatingSchedule(:final nextDue):
            expect(nextDue, today.addDays(7));
          case SeasonalSchedule(:final months, :final nextDue):
            expect(months, contains(nextDue.month));
            expect(nextDue.day, 1);
          default:
            fail('Unexpected schedule for ${job.name}');
        }
      }
    });
  });
}
