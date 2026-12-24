import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/due_rules.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';

/// One job in a list: its name, category and kind, and when it's due.
class JobTile extends StatelessWidget {
  const JobTile({
    super.key,
    required this.job,
    required this.today,
    this.categoryName,
    this.showSchedule = true,
  });

  final Job job;
  final LocalDate today;

  /// Shown under the name. Leave null on a screen that is already about one
  /// category.
  final String? categoryName;

  /// Whether to say what kind of job it is ("Every 2 weeks"). Off on a
  /// screen where every job is the same kind.
  final bool showSchedule;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      ?categoryName,
      if (showSchedule) describeSchedule(job.schedule),
    ].join(' · ');
    return ListTile(
      title: Text(job.name),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      trailing: _trailing(context),
      onTap: () => context.push('/jobs/${job.id}'),
    );
  }

  Widget? _trailing(BuildContext context) {
    if (job.isArchived) return const Text('Archived');
    final finished = job.finishedOn;
    if (finished != null) return Text('Done ${formatShortDate(finished)}');
    final due = job.dueDate;
    if (due == null) return null;
    return DueChip(due: due, today: today);
  }
}

/// "Due tomorrow", "Overdue by 3 days" and so on, highlighted when overdue.
class DueChip extends StatelessWidget {
  const DueChip({super.key, required this.due, required this.today});

  final LocalDate due;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final overdue = due < today;
    final isToday = due == today;
    return Column(
      mainAxisAlignment: .center,
      crossAxisAlignment: .end,
      children: [
        Text(
          describeDue(due, today),
          style: TextStyle(
            color: overdue
                ? scheme.error
                : isToday
                ? scheme.primary
                : null,
            fontWeight: overdue || isToday ? .bold : null,
          ),
        ),
        Text(
          formatShortDate(due),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

const _months = [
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
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Fri 1 May 2026".
String formatShortDate(LocalDate date) {
  final weekday = _weekdays[date.toDateTime().weekday - 1];
  return '$weekday ${date.day} ${_months[date.month - 1]} ${date.year}';
}
