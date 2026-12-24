import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/due_rules.dart';
import '../common/async_views.dart';
import '../common/job_tile.dart';
import '../shell/home_shell.dart';

/// The first screen: dated jobs, soonest first, overdue ones at the top.
class UpcomingScreen extends ConsumerWidget {
  const UpcomingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(jobsProvider);
    final categories = ref.watch(categoriesProvider);
    final today = ref.watch(todayProvider);
    final wide = MediaQuery.sizeOf(context).width >= 720;

    Future<void> refresh() => reloadAll(ref);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Upcoming'),
        actions: [if (!wide) const SignOutButton()],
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
          if (sections.isEmpty) {
            return RefreshIndicator(
              onRefresh: refresh,
              child: ListView(
                children: const [
                  SizedBox(height: 80),
                  EmptyView(
                    icon: Icons.event_available_outlined,
                    title: 'Nothing scheduled',
                    message:
                        'Jobs with a due date show here. Add one with the '
                        'button below.',
                  ),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: refresh,
            child: ReadableWidth(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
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
                      for (final job in list)
                        JobTile(
                          job: job,
                          today: today,
                          categoryName: names[job.categoryId],
                        ),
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
