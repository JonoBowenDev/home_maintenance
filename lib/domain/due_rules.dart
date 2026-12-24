import 'local_date.dart';
import 'models.dart';

const monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const shortMonthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// The date one [interval] after [from].
LocalDate addInterval(LocalDate from, RepeatInterval interval) =>
    switch (interval.unit) {
      RepeatUnit.day => from.addDays(interval.every),
      RepeatUnit.week => from.addDays(interval.every * 7),
      RepeatUnit.month => from.addMonths(interval.every),
      RepeatUnit.year => from.addYears(interval.every),
    };

/// The last day of [date]'s month.
LocalDate endOfMonth(LocalDate date) =>
    LocalDate(date.year, date.month, 1).addMonths(1).addDays(-1);

/// The 1st of the first of [months] that comes strictly after [after].
LocalDate nextSeasonStart(List<int> months, LocalDate after) {
  for (var year = after.year; year <= after.year + 1; year++) {
    for (final month in months) {
      final start = LocalDate(year, month, 1);
      if (start > after) return start;
    }
  }
  throw ArgumentError.value(months, 'months', 'needs at least one month');
}

/// The first due date for a new seasonal job: this month if it is one of
/// [months], otherwise the next one.
LocalDate firstSeasonDue(List<int> months, LocalDate today) {
  if (months.contains(today.month)) {
    return LocalDate(today.year, today.month, 1);
  }
  return nextSeasonStart(months, today);
}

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
///
/// A seasonal job moves to its next listed month after both the day it was
/// done and the month it was due, so doing October's job in late September
/// doesn't make it due again a week later.
CompletionOutcome planCompletion(Job job, LocalDate doneOn) =>
    switch (job.schedule) {
      RepeatingSchedule(:final interval) => RescheduleOutcome(
        addInterval(doneOn, interval),
      ),
      SeasonalSchedule(:final months, :final nextDue) => RescheduleOutcome(
        nextSeasonStart(months, doneOn > nextDue ? doneOn : nextDue),
      ),
      DatedSchedule() || SomedaySchedule() => FinishOutcome(doneOn),
    };

/// The last day [job] can be done before it is overdue: its due date, or for
/// a seasonal job the end of its month.
LocalDate? lastDayDue(Job job) {
  final due = job.dueDate;
  if (due == null) return null;
  return job.schedule is SeasonalSchedule ? endOfMonth(due) : due;
}

bool isOverdue(Job job, LocalDate today) {
  final last = lastDayDue(job);
  return job.isActive && last != null && last.isBefore(today);
}

/// Due now: due today or earlier, but not yet overdue (a seasonal job in its
/// month).
bool isDueNow(Job job, LocalDate today) {
  final due = job.dueDate;
  return job.isActive && due != null && due <= today && !isOverdue(job, today);
}

/// Sorts by priority (urgent first), then name.
int compareByPriority(Job a, Job b) {
  final byPriority = a.priority.index.compareTo(b.priority.index);
  return byPriority != 0
      ? byPriority
      : a.name.toLowerCase().compareTo(b.name.toLowerCase());
}

/// Active dated jobs split into the sections of the Upcoming screen, plus
/// urgent jobs that have no date, which go first.
final class UpcomingSections {
  const UpcomingSections({
    required this.overdue,
    required this.today,
    required this.later,
    this.urgentUndated = const [],
  });

  final List<Job> urgentUndated;
  final List<Job> overdue;
  final List<Job> today;
  final List<Job> later;

  bool get isEmpty =>
      urgentUndated.isEmpty &&
      overdue.isEmpty &&
      today.isEmpty &&
      later.isEmpty;
}

/// Sorts active jobs that have a due date, soonest first, with overdue jobs
/// at the top. Urgent jobs with no date are listed separately; other jobs
/// with no date, finished jobs and archived jobs are left out. Within a day,
/// more urgent jobs come first.
UpcomingSections upcomingSections(Iterable<Job> jobs, LocalDate today) {
  final dated =
      jobs.where((job) => job.isActive && job.dueDate != null).toList()
        ..sort((a, b) {
          final byDate = a.dueDate!.compareTo(b.dueDate!);
          return byDate != 0 ? byDate : compareByPriority(a, b);
        });
  return UpcomingSections(
    urgentUndated:
        jobs
            .where(
              (job) =>
                  job.isActive &&
                  job.dueDate == null &&
                  job.priority == Priority.urgent,
            )
            .toList()
          ..sort(compareByPriority),
    overdue: [
      for (final job in dated)
        if (isOverdue(job, today)) job,
    ],
    today: [
      for (final job in dated)
        if (isDueNow(job, today)) job,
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

/// When [job] is due, in words. Seasonal jobs are described by month.
String? describeJobDue(Job job, LocalDate today) {
  final due = job.dueDate;
  if (due == null) return null;
  if (job.schedule is! SeasonalSchedule) return describeDue(due, today);
  final month = monthNames[due.month - 1];
  if (isOverdue(job, today)) return 'Overdue since $month';
  if (due <= today) return 'Due this month';
  final sameYearOrSoon = today.daysUntil(due) < 330;
  return sameYearOrSoon ? 'Due in $month' : 'Due in $month ${due.year}';
}

/// A plain description of what kind of job this is.
String describeSchedule(Schedule schedule) => switch (schedule) {
  RepeatingSchedule(:final interval) => interval.toString(),
  SeasonalSchedule(:final months) => 'Every ${describeMonths(months)}',
  DatedSchedule() => 'One-off',
  SomedaySchedule() => 'One-off, any time',
};

/// "October", "April and October", "Jan, Apr, Jul and Oct".
String describeMonths(List<int> months) {
  final names = months.length <= 2
      ? [for (final m in months) monthNames[m - 1]]
      : [for (final m in months) shortMonthNames[m - 1]];
  if (names.length == 1) return names.single;
  return '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
}

/// How far a job can be pushed back without marking it done.
enum Snooze {
  week('1 week'),
  twoWeeks('2 weeks'),
  month('1 month');

  const Snooze(this.label);

  final String label;
}

/// The new due date when [job] is pushed back by [snooze]: counted from its
/// due date, or from today if it is already overdue. Null for a job with no
/// date.
LocalDate? snoozedDue(Job job, Snooze snooze, LocalDate today) {
  final due = job.dueDate;
  if (due == null) return null;
  final from = due < today ? today : due;
  return switch (snooze) {
    Snooze.week => from.addDays(7),
    Snooze.twoWeeks => from.addDays(14),
    Snooze.month => from.addMonths(1),
  };
}

/// The numbers at the top of the Upcoming screen.
final class HomeSummary {
  const HomeSummary({
    required this.overdue,
    required this.dueThisWeek,
    required this.doneThisYear,
    required this.spentThisYear,
  });

  final int overdue;

  /// Due from today to 6 days ahead, not counting overdue ones.
  final int dueThisWeek;
  final int doneThisYear;
  final double spentThisYear;
}

HomeSummary summarise(
  Iterable<Job> jobs,
  Iterable<Completion> completions,
  LocalDate today,
) {
  final weekEnd = today.addDays(6);
  final thisYear = completions.where((c) => c.doneOn.year == today.year);
  return HomeSummary(
    overdue: jobs.where((j) => isOverdue(j, today)).length,
    dueThisWeek: jobs.where((j) {
      final due = j.dueDate;
      return j.isActive &&
          due != null &&
          !isOverdue(j, today) &&
          due <= weekEnd;
    }).length,
    doneThisYear: thisYear.length,
    spentThisYear: thisYear.fold(0, (sum, c) => sum + (c.cost ?? 0)),
  );
}

/// "$1,250" or "$89.50".
String formatMoney(double amount) {
  final cents = (amount * 100).round();
  final dollars = cents ~/ 100;
  final rest = cents % 100;
  final digits = dollars.toString();
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(',');
    grouped.write(digits[i]);
  }
  return rest == 0
      ? '\$$grouped'
      : '\$$grouped.${rest.toString().padLeft(2, '0')}';
}

/// Turns "Rebuild Rear Stairs" into "Rebuild rear stairs". Words in capitals
/// (BBQ, HWS) and words with a capital inside (iPhone) are left alone, as is
/// the first word. Returns null if nothing would change.
String? toSentenceCase(String name) {
  final words = name.split(' ');
  var changed = false;
  for (var i = 1; i < words.length; i++) {
    final word = words[i];
    final isCapitalised =
        word.length > 1 &&
        RegExp(r'^[A-Z][a-z]').hasMatch(word) &&
        word.substring(1) == word.substring(1).toLowerCase();
    if (isCapitalised) {
      words[i] = word.toLowerCase();
      changed = true;
    }
  }
  return changed ? words.join(' ') : null;
}
