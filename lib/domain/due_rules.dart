import 'local_date.dart';
import 'models.dart';

/// The date one [interval] after [from].
LocalDate addInterval(LocalDate from, RepeatInterval interval) =>
    switch (interval.unit) {
      RepeatUnit.day => from.addDays(interval.every),
      RepeatUnit.week => from.addDays(interval.every * 7),
      RepeatUnit.month => from.addMonths(interval.every),
      RepeatUnit.year => from.addYears(interval.every),
    };

/// What finishing a job changes.
sealed class CompletionOutcome {
  const CompletionOutcome();
}

/// A repeating job stays on the lists with a new due date.
final class RescheduleOutcome extends CompletionOutcome {
  const RescheduleOutcome(this.nextDue);

  final LocalDate nextDue;
}

/// A one-off job leaves the lists, finished on the given date.
final class FinishOutcome extends CompletionOutcome {
  const FinishOutcome(this.finishedOn);

  final LocalDate finishedOn;
}

/// Works out what happens when [job] is done on [doneOn].
///
/// A repeating job is next due one interval after the day it was **done**,
/// never the day it was scheduled: gutters due 1 March but cleaned 1 May
/// are next due 1 May the following year.
CompletionOutcome planCompletion(Job job, LocalDate doneOn) =>
    switch (job.schedule) {
      RepeatingSchedule(:final interval) => RescheduleOutcome(
        addInterval(doneOn, interval),
      ),
      DatedSchedule() || SomedaySchedule() => FinishOutcome(doneOn),
    };

bool isOverdue(Job job, LocalDate today) {
  final due = job.dueDate;
  return job.isActive && due != null && due.isBefore(today);
}

/// Active dated jobs split into the sections of the Upcoming screen.
final class UpcomingSections {
  const UpcomingSections({
    required this.overdue,
    required this.today,
    required this.later,
  });

  final List<Job> overdue;
  final List<Job> today;
  final List<Job> later;

  bool get isEmpty => overdue.isEmpty && today.isEmpty && later.isEmpty;
}

/// Sorts active jobs that have a due date, soonest first, with overdue jobs
/// at the top. Jobs with no date, finished jobs and archived jobs are left
/// out.
UpcomingSections upcomingSections(Iterable<Job> jobs, LocalDate today) {
  final dated =
      jobs.where((job) => job.isActive && job.dueDate != null).toList()
        ..sort((a, b) {
          final byDate = a.dueDate!.compareTo(b.dueDate!);
          return byDate != 0
              ? byDate
              : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
  return UpcomingSections(
    overdue: [
      for (final job in dated)
        if (job.dueDate! < today) job,
    ],
    today: [
      for (final job in dated)
        if (job.dueDate! == today) job,
    ],
    later: [
      for (final job in dated)
        if (job.dueDate! > today) job,
    ],
  );
}

/// A short, plain description of when [due] is, relative to [today].
String describeDue(LocalDate due, LocalDate today) {
  final days = today.daysUntil(due);
  if (days == 0) return 'Due today';
  if (days == 1) return 'Due tomorrow';
  if (days == -1) return 'Overdue by 1 day';
  if (days < 0) return 'Overdue by ${-days} days';
  if (days < 7) return 'Due in $days days';
  if (days < 14) return 'Due in 1 week';
  if (days < 60) return 'Due in ${days ~/ 7} weeks';
  final months = (days / 30.4).round();
  return 'Due in $months months';
}

/// A plain description of what kind of job this is.
String describeSchedule(Schedule schedule) => switch (schedule) {
  RepeatingSchedule(:final interval) => interval.toString(),
  DatedSchedule() => 'One-off',
  SomedaySchedule() => 'One-off, any time',
};
