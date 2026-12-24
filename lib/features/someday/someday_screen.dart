import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/models.dart';
import '../common/async_views.dart';
import '../common/job_tile.dart';

/// Jobs with no date, grouped by category.
class SomedayScreen extends ConsumerWidget {
  const SomedayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(jobsProvider);
    final categories = ref.watch(categoriesProvider);
    final today = ref.watch(todayProvider);

    Future<void> refresh() => reloadAll(ref);

    return Scaffold(
      appBar: AppBar(title: const Text('Someday')),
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
          final someday =
              jobs.value!
                  .where(
                    (job) => job.isActive && job.schedule is SomedaySchedule,
                  )
                  .toList()
                ..sort(
                  (a, b) =>
                      a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                );
          if (someday.isEmpty) {
            return const EmptyView(
              icon: Icons.inbox_outlined,
              title: 'No someday jobs',
              message: 'Jobs with no due date, like "Rebuild stairs", go here.',
            );
          }
          return RefreshIndicator(
            onRefresh: refresh,
            child: ReadableWidth(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  for (final category in categories.value!)
                    if (someday.any((j) => j.categoryId == category.id)) ...[
                      SectionHeader(category.name),
                      for (final job in someday.where(
                        (j) => j.categoryId == category.id,
                      ))
                        JobTile(job: job, today: today),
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
