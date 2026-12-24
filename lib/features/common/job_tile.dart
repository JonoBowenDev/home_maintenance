import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/due_rules.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';
import 'category_icons.dart';
import 'layout.dart';
import 'quick_actions.dart';

/// One job in a list, as a card: a tick button to mark it done, its name,
/// tags (urgency, kind of work, category, schedule), and when it's due.
///
/// Swipe right to mark it done, or left to push it back a week. Both offer
/// Undo for a few seconds before saving.
class JobTile extends ConsumerWidget {
  const JobTile({
    super.key,
    required this.job,
    required this.today,
    this.category,
    this.showSchedule = true,
    this.quickActions = true,
  });

  final Job job;
  final LocalDate today;

  /// Shown under the name, with its icon. Leave null on a screen that is
  /// already about one category.
  final Category? category;

  /// Whether to say what kind of job it is ("Every 2 weeks"). Off on a
  /// screen where every job is the same kind.
  final bool showSchedule;

  /// Whether to offer the tick button and swipes. Only active jobs get them.
  final bool quickActions;

  void _open(BuildContext context, WidgetRef ref) {
    if (isTwoPane(context)) {
      ref.read(selectedJobIdProvider.notifier).select(job.id);
    } else {
      context.push('/jobs/${job.id}');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Hidden while waiting for Undo.
    if (ref.watch(pendingJobIdsProvider).contains(job.id)) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected =
        isTwoPane(context) && ref.watch(selectedJobIdProvider) == job.id;
    final canAct = quickActions && job.isActive;
    final compact = MediaQuery.sizeOf(context).width < 600;

    final card = Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      color: selected ? scheme.secondaryContainer : null,
      child: ListTile(
        contentPadding: EdgeInsets.only(left: canAct ? 4 : 16, right: 8),
        leading: canAct
            ? IconButton(
                tooltip: 'Mark as done',
                icon: Icon(Icons.radio_button_unchecked, color: scheme.outline),
                onPressed: () => quickComplete(context, job),
              )
            : null,
        title: Text(
          job.name,
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: .w500),
        ),
        subtitle: _tags(context, compact: compact),
        // On a phone the due date is in the line under the name instead,
        // so long names get the full width.
        trailing: compact
            ? null
            : _status(context) ??
                  Icon(Icons.chevron_right, color: scheme.outline),
        onTap: () => _open(context, ref),
      ),
    );

    if (!canAct) return card;
    final canSnooze = job.dueDate != null;
    return Dismissible(
      key: ValueKey('swipe-${job.id}'),
      direction: canSnooze ? .horizontal : .startToEnd,
      background: _SwipeBackground(
        color: scheme.primaryContainer,
        foreground: scheme.onPrimaryContainer,
        icon: Icons.check,
        label: 'Done',
        alignment: .centerLeft,
      ),
      secondaryBackground: _SwipeBackground(
        color: scheme.tertiaryContainer,
        foreground: scheme.onTertiaryContainer,
        icon: Icons.snooze,
        label: 'Push back a week',
        alignment: .centerRight,
      ),
      confirmDismiss: (direction) async {
        if (direction == .startToEnd) {
          quickComplete(context, job);
        } else {
          snoozeJob(context, job, Snooze.week);
        }
        return true;
      },
      child: card,
    );
  }

  Widget? _tags(BuildContext context, {required bool compact}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final spans = <InlineSpan>[];
    void add(InlineSpan span) {
      if (spans.isNotEmpty) spans.add(const TextSpan(text: '  ·  '));
      spans.add(span);
    }

    if (compact) {
      if (_compactStatus(context) case final status?) add(status);
    }

    if (job.priority != Priority.normal && job.isActive) {
      add(
        TextSpan(
          text: job.priority.label,
          style: TextStyle(
            color: job.priority == Priority.urgent
                ? scheme.error
                : scheme.tertiary,
            fontWeight: .bold,
          ),
        ),
      );
    }
    if (job.workType != WorkType.maintenance) {
      add(TextSpan(text: job.workType.label));
    }
    final category = this.category;
    if (category != null) {
      add(
        TextSpan(
          children: [
            WidgetSpan(
              alignment: .middle,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(
                  iconFor(category),
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            TextSpan(text: category.name),
          ],
        ),
      );
    }
    if (showSchedule) add(TextSpan(text: describeSchedule(job.schedule)));
    if (spans.isEmpty) return null;
    return Text.rich(TextSpan(children: spans), style: style);
  }

  /// The status as a coloured piece of the line under the name, for phones.
  InlineSpan? _compactStatus(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (job.isArchived) return const TextSpan(text: 'Archived');
    final finished = job.finishedOn;
    if (finished != null) {
      return TextSpan(text: 'Done ${formatShortDate(finished)}');
    }
    final text = describeJobDue(job, today);
    if (text == null) return null;
    final overdue = isOverdue(job, today);
    final now = isDueNow(job, today);
    return TextSpan(
      text: text,
      style: TextStyle(
        color: overdue
            ? scheme.error
            : now
            ? scheme.primary
            : scheme.onSurface,
        fontWeight: overdue || now ? .bold : .w500,
      ),
    );
  }

  Widget? _status(BuildContext context) {
    if (job.isArchived) return const Text('Archived');
    final finished = job.finishedOn;
    if (finished != null) return Text('Done ${formatShortDate(finished)}');
    if (job.dueDate == null) return null;
    return DueChip(job: job, today: today);
  }
}

class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground({
    required this.color,
    required this.foreground,
    required this.icon,
    required this.label,
    required this.alignment,
  });

  final Color color;
  final Color foreground;
  final IconData icon;
  final String label;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: alignment,
      child: Row(
        mainAxisSize: .min,
        children: [
          Icon(icon, color: foreground),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(color: foreground)),
        ],
      ),
    );
  }
}

/// "Due tomorrow", "Overdue by 3 days" and so on, highlighted when overdue
/// or due now.
class DueChip extends StatelessWidget {
  const DueChip({super.key, required this.job, required this.today});

  final Job job;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final due = job.dueDate!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final overdue = isOverdue(job, today);
    final now = isDueNow(job, today);
    return Column(
      mainAxisAlignment: .center,
      crossAxisAlignment: .end,
      children: [
        Text(
          describeJobDue(job, today)!,
          style: theme.textTheme.labelLarge?.copyWith(
            color: overdue
                ? scheme.error
                : now
                ? scheme.primary
                : scheme.onSurface,
            fontWeight: overdue || now ? .bold : .w500,
          ),
        ),
        if (job.schedule is! SeasonalSchedule)
          Text(
            formatShortDate(due),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

const _months = shortMonthNames;
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Fri 1 May 2026".
String formatShortDate(LocalDate date) {
  final weekday = _weekdays[date.toDateTime().weekday - 1];
  return '$weekday ${date.day} ${_months[date.month - 1]} ${date.year}';
}

/// "May 2026".
String formatMonthYear(LocalDate date) =>
    '${monthNames[date.month - 1]} ${date.year}';
