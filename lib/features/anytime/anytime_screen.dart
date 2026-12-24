import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/models.dart';
import '../common/async_views.dart';
import '../common/category_icons.dart';
import '../common/job_tile.dart';
import '../shell/home_shell.dart';

/// One-off jobs with no due date ("Rebuild stairs"), grouped by category.
///
/// Every job here is the same kind, so the screen says so once at the top
/// instead of labelling each job.
class AnytimeScreen extends ConsumerWidget {
  const AnytimeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(jobsProvider);
    final categories = ref.watch(categoriesProvider);
    final today = ref.watch(todayProvider);

    Future<void> refresh() => reloadAll(ref);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Anytime'),
        actions: const [SettingsButton()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        // Several tabs stay alive at once, so their buttons must not share
        // the default hero tag.
        heroTag: null,
        onPressed: () => context.push('/jobs/new?kind=someday'),
        icon: const Icon(Icons.add),
        label: const Text('Add job'),
      ),
      body: AsyncValuesView(
        values: [jobs, categories],
        onRetry: refresh,
        builder: (context) {
          final anytime =
              jobs.value!
                  .where(
                    (job) => job.isActive && job.schedule is SomedaySchedule,
                  )
                  .toList()
                ..sort(
                  (a, b) =>
                      a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                );
          return RefreshIndicator(
            onRefresh: refresh,
            child: ReadableWidth(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  const _Intro(),
                  if (anytime.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: EmptyView(
                        icon: Icons.checklist_outlined,
                        title: 'Nothing here yet',
                        message:
                            'Bigger one-off jobs with no deadline go here, '
                            'like "Rebuild stairs" or "Install ceiling fans".',
                      ),
                    ),
                  for (final category in categories.value!)
                    if (anytime.any((j) => j.categoryId == category.id)) ...[
                      SectionHeader(
                        category.name,
                        icon: iconForCategory(category.name),
                      ),
                      for (final job in anytime.where(
                        (j) => j.categoryId == category.id,
                      ))
                        JobTile(job: job, today: today, showSchedule: false),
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

class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Text(
        'One-off jobs with no due date. Do them whenever suits, or give one '
        'a date to move it to Upcoming.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
