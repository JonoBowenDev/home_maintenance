import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/due_rules.dart';
import '../../domain/models.dart';
import '../common/async_views.dart';
import '../common/category_icons.dart';
import '../common/job_tile.dart';
import '../common/layout.dart';
import '../common/quick_actions.dart';
import 'work_type_filter.dart';

/// One-off jobs with no due date ("Rebuild stairs"), most urgent first, or
/// grouped by category.
///
/// Every job here is the same kind, so the screen says so once at the top
/// instead of labelling each job.
class AnytimeScreen extends ConsumerStatefulWidget {
  const AnytimeScreen({super.key});

  @override
  ConsumerState<AnytimeScreen> createState() => _AnytimeScreenState();
}

class _AnytimeScreenState extends ConsumerState<AnytimeScreen> {
  WorkType? _type;
  bool _byCategory = false;

  @override
  Widget build(BuildContext context) {
    final jobs = ref.watch(jobsProvider);
    final categories = ref.watch(categoriesProvider);
    final today = ref.watch(todayProvider);

    Future<void> refresh() => reloadAll(ref);

    return Scaffold(
      appBar: mainAppBar(context, title: 'Anytime'),
      floatingActionButton: phoneFab(
        context,
        FloatingActionButton.extended(
          // Several tabs stay alive at once, so their buttons must not share
          // the default hero tag.
          heroTag: null,
          onPressed: () => context.push('/jobs/new?kind=someday'),
          icon: const Icon(Icons.add),
          label: const Text('Add job'),
        ),
      ),
      body: AsyncValuesView(
        values: [jobs, categories],
        onRetry: refresh,
        builder: (context) {
          final byId = {for (final c in categories.value!) c.id: c};
          final allAnytime = withoutPending(
            ref,
            jobs.value!.where(
              (job) => job.isActive && job.schedule is SomedaySchedule,
            ),
          );
          final anytime =
              allAnytime
                  .where((j) => _type == null || j.workType == _type)
                  .toList()
                ..sort(compareByPriority);

          final List<Widget> groups;
          if (_byCategory) {
            groups = [
              for (final category in categories.value!)
                if (anytime.any((j) => j.categoryId == category.id)) ...[
                  SectionHeader(category.name, icon: iconFor(category)),
                  for (final job in anytime.where(
                    (j) => j.categoryId == category.id,
                  ))
                    JobTile(job: job, today: today, showSchedule: false),
                ],
            ];
          } else {
            groups = [
              for (final priority in Priority.values)
                if (anytime.any((j) => j.priority == priority)) ...[
                  SectionHeader(
                    priority == Priority.normal ? 'Whenever' : priority.label,
                    color: priority == Priority.urgent
                        ? Theme.of(context).colorScheme.error
                        : null,
                  ),
                  for (final job in anytime.where(
                    (j) => j.priority == priority,
                  ))
                    JobTile(
                      job: job,
                      today: today,
                      category: byId[job.categoryId],
                      showSchedule: false,
                    ),
                ],
            ];
          }

          return RefreshIndicator(
            onRefresh: refresh,
            child: ReadableWidth(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  const _Intro(),
                  if (allAnytime.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: .center,
                        children: [
                          WorkTypeFilter(
                            selected: _type,
                            onChanged: (t) => setState(() => _type = t),
                          ),
                          SegmentedButton<bool>(
                            showSelectedIcon: false,
                            style: const ButtonStyle(
                              visualDensity: VisualDensity.compact,
                            ),
                            segments: const [
                              ButtonSegment(
                                value: false,
                                label: Text('By priority'),
                              ),
                              ButtonSegment(
                                value: true,
                                label: Text('By category'),
                              ),
                            ],
                            selected: {_byCategory},
                            onSelectionChanged: (s) =>
                                setState(() => _byCategory = s.single),
                          ),
                        ],
                      ),
                    ),
                  if (allAnytime.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: EmptyView(
                        icon: Icons.checklist_outlined,
                        title: 'Nothing here yet',
                        message:
                            'Repairs and projects with no deadline go here, '
                            'like "Rebuild stairs" or "Install ceiling fans".',
                      ),
                    )
                  else if (anytime.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Nothing of that kind.'),
                    ),
                  ...groups,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Text(
        'One-off jobs with no due date. Mark a job Urgent to put it at the '
        'top of Upcoming, or give it a date.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
