import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/due_rules.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';
import '../common/async_views.dart';
import '../common/job_tile.dart';
import '../shell/home_shell.dart';
import 'calendar_strip.dart';

/// The first screen: a small two-week calendar, then dated jobs, soonest
/// first, with overdue ones at the top.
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
    final today = ref.watch(todayProvider);

    Future<void> refresh() => reloadAll(ref);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Upcoming'),
        actions: const [SettingsButton()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        // Several tabs stay alive at once, so their buttons must not share
        // the default hero tag.
        heroTag: null,
        onPressed: () => context.push('/jobs/new'),
        icon: const Icon(Icons.add),
        label: const Text('Add job'),
      ),
      body: AsyncValuesView(
        values: [jobs, categories],
        onRetry: refresh,
        builder: (context) {
          final names = {for (final c in categories.value!) c.id: c.name};
          final sections = upcomingSections(jobs.value!, today);
          final dueCounts = <LocalDate, int>{};
          for (final job in [
            ...sections.overdue,
            ...sections.today,
            ...sections.later,
          ]) {
            dueCounts.update(job.dueDate!, (n) => n + 1, ifAbsent: () => 1);
          }
          final selected = _selected;

          Widget tile(Job job) => JobTile(
            job: job,
            today: today,
            categoryName: names[job.categoryId],
          );

          return RefreshIndicator(
            onRefresh: refresh,
            child: ReadableWidth(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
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
                    for (final job in [
                      ...sections.overdue,
                      ...sections.today,
                      ...sections.later,
                    ])
                      if (job.dueDate == selected) tile(job),
                  ] else if (sections.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: EmptyView(
                        icon: Icons.event_available_outlined,
                        title: 'Nothing scheduled',
                        message:
                            'Maintenance jobs with a due date show here, '
                            'such as cleaning the gutters every year. Add '
                            'one with the button below.',
                      ),
                    )
                  else
                    for (final (title, list, color) in [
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
