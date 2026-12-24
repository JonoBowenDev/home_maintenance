import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/due_rules.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';
import '../common/async_views.dart';
import '../common/job_tile.dart';
import '../common/layout.dart';
import '../common/quick_actions.dart';
import 'calendar_strip.dart';

/// The first screen: a summary, a small two-week calendar, then urgent jobs
/// and dated jobs, soonest first, with overdue ones at the top.
class UpcomingScreen extends ConsumerStatefulWidget {
  const UpcomingScreen({super.key});

  @override
  ConsumerState<UpcomingScreen> createState() => _UpcomingScreenState();
}

class _UpcomingScreenState extends ConsumerState<UpcomingScreen> {
  /// A day picked on the calendar. Null shows every upcoming job.
  LocalDate? _selected;

  @override
  Widget build(BuildContext context) {
    final jobs = ref.watch(jobsProvider);
    final categories = ref.watch(categoriesProvider);
    final completions = ref.watch(completionsProvider);
    final today = ref.watch(todayProvider);

    Future<void> refresh() => reloadAll(ref);

    return Scaffold(
      appBar: mainAppBar(context, title: 'Upcoming'),
      floatingActionButton: phoneFab(
        context,
        FloatingActionButton.extended(
          // Several tabs stay alive at once, so their buttons must not share
          // the default hero tag.
          heroTag: null,
          onPressed: () => context.push('/jobs/new'),
          icon: const Icon(Icons.add),
          label: const Text('Add job'),
        ),
      ),
      body: AsyncValuesView(
        values: [jobs, categories],
        onRetry: refresh,
        builder: (context) {
          final byId = {for (final c in categories.value!) c.id: c};
          final visible = withoutPending(ref, jobs.value!);
          final sections = upcomingSections(visible, today);
          final summary = summarise(
            jobs.value!,
            completions.value ?? const [],
            today,
          );
          final dated = [
            ...sections.overdue,
            ...sections.today,
            ...sections.later,
          ];
          final dueCounts = <LocalDate, int>{};
          for (final job in dated) {
            dueCounts.update(job.dueDate!, (n) => n + 1, ifAbsent: () => 1);
          }
          final selected = _selected;
          final activeCount = jobs.value!.where((j) => j.isActive).length;

          Widget tile(Job job) =>
              JobTile(job: job, today: today, category: byId[job.categoryId]);

          return RefreshIndicator(
            onRefresh: refresh,
            child: ReadableWidth(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  _Summary(summary: summary),
                  if (activeCount < 5) const _StarterPrompt(),
                  CalendarStrip(
                    today: today,
                    dueCounts: dueCounts,
                    selected: selected,
                    onSelected: (day) => setState(() => _selected = day),
                  ),
                  const Divider(height: 16),
                  if (selected != null) ...[
                    _SelectedDayHeader(
                      day: selected,
                      onClear: () => setState(() => _selected = null),
                    ),
                    if ((dueCounts[selected] ?? 0) == 0)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Nothing due that day.'),
                      ),
                    for (final job in dated)
                      if (job.dueDate == selected) tile(job),
                  ] else if (sections.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: EmptyView(
                        icon: Icons.event_available_outlined,
                        title: 'Nothing scheduled',
                        message:
                            'Jobs with a due date show here, such as cleaning '
                            'the gutters every October.',
                      ),
                    )
                  else
                    for (final (title, list, color) in [
                      (
                        'Urgent',
                        sections.urgentUndated,
                        Theme.of(context).colorScheme.error,
                      ),
                      (
                        'Overdue',
                        sections.overdue,
                        Theme.of(context).colorScheme.error,
                      ),
                      ('Today', sections.today, null),
                      ('Coming up', sections.later, null),
                    ])
                      if (list.isNotEmpty) ...[
                        SectionHeader(title, color: color),
                        for (final job in list) tile(job),
                      ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Four numbers: overdue, due this week, done this year, spent this year.
class _Summary extends StatelessWidget {
  const _Summary({required this.summary});

  final HomeSummary summary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          _Stat(
            value: '${summary.overdue}',
            label: 'Overdue',
            color: summary.overdue > 0 ? scheme.error : null,
          ),
          _Stat(value: '${summary.dueThisWeek}', label: 'This week'),
          _Stat(value: '${summary.doneThisYear}', label: 'Done this year'),
          _Stat(
            value: formatMoney(summary.spentThisYear),
            label: 'Spent this year',
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.color});

  final String value;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          child: Column(
            children: [
              FittedBox(
                child: Text(
                  value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: color,
                    fontWeight: .bold,
                  ),
                ),
              ),
              Text(
                label,
                textAlign: .center,
                maxLines: 2,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown while there are only a few jobs: a shortcut to the starter list.
class _StarterPrompt extends StatelessWidget {
  const _StarterPrompt();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      color: scheme.primaryContainer,
      child: ListTile(
        leading: Icon(
          Icons.playlist_add_check,
          color: scheme.onPrimaryContainer,
        ),
        title: Text(
          'Add common jobs',
          style: TextStyle(color: scheme.onPrimaryContainer),
        ),
        subtitle: Text(
          'Smoke alarms, gutters, termites and more, with sensible timing.',
          style: TextStyle(color: scheme.onPrimaryContainer),
        ),
        trailing: Icon(Icons.chevron_right, color: scheme.onPrimaryContainer),
        onTap: () => context.push('/starter-jobs'),
      ),
    );
  }
}

class _SelectedDayHeader extends StatelessWidget {
  const _SelectedDayHeader({required this.day, required this.onClear});

  final LocalDate day;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Due ${formatShortDate(day)}',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: .bold,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: onClear,
            icon: const Icon(Icons.close, size: 18),
            label: const Text('Show all'),
          ),
        ],
      ),
    );
  }
}
