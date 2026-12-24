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
import 'category_dialogs.dart';

/// Every category, with how much is to do, what's overdue and what's next.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    final jobs = ref.watch(jobsProvider);
    final today = ref.watch(todayProvider);

    return Scaffold(
      appBar: mainAppBar(
        context,
        title: 'Categories',
        wideActions: [
          FilledButton.tonalIcon(
            onPressed: () => createCategoryInteractively(context, ref),
            icon: const Icon(Icons.create_new_folder_outlined),
            label: const Text('New category'),
          ),
        ],
      ),
      floatingActionButton: phoneFab(
        context,
        FloatingActionButton.extended(
          // Several tabs stay alive at once, so their buttons must not share
          // the default hero tag.
          heroTag: null,
          onPressed: () => createCategoryInteractively(context, ref),
          icon: const Icon(Icons.create_new_folder_outlined),
          label: const Text('New category'),
        ),
      ),
      body: AsyncValuesView(
        values: [categories, jobs],
        onRetry: () => reloadAll(ref),
        builder: (context) {
          final list = categories.value!;
          if (list.isEmpty) {
            return const EmptyView(
              icon: Icons.folder_outlined,
              title: 'No categories yet',
              message:
                  'Categories group your jobs by where they are: Exterior, '
                  'Interior, Garden, or Systems & appliances.',
            );
          }
          return RefreshIndicator(
            onRefresh: () => reloadAll(ref),
            child: ReadableWidth(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 96),
                children: [
                  for (final category in list)
                    _CategoryCard(
                      category: category,
                      jobs: jobs.value!
                          .where(
                            (j) => j.isActive && j.categoryId == category.id,
                          )
                          .toList(),
                      today: today,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.jobs,
    required this.today,
  });

  final Category category;

  /// The category's active jobs.
  final List<Job> jobs;
  final dynamic today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final overdue = jobs.where((j) => isOverdue(j, today)).length;
    final next =
        jobs.where((j) => j.dueDate != null && !isOverdue(j, today)).toList()
          ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
    final lines = <InlineSpan>[
      TextSpan(
        text: jobs.isEmpty
            ? 'Nothing to do'
            : jobs.length == 1
            ? '1 job to do'
            : '${jobs.length} jobs to do',
      ),
      if (overdue > 0)
        TextSpan(
          text: '  ·  $overdue overdue',
          style: TextStyle(color: theme.colorScheme.error, fontWeight: .bold),
        ),
      if (next.isNotEmpty)
        TextSpan(
          text:
              '\nNext: ${next.first.name}, '
              '${formatShortDate(next.first.dueDate!)}',
        ),
    ];
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: ListTile(
        leading: CategoryAvatar(category),
        title: Text(
          category.name,
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: .w500),
        ),
        subtitle: Text.rich(
          TextSpan(children: lines),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        isThreeLine: next.isNotEmpty,
        trailing: Icon(Icons.chevron_right, color: theme.colorScheme.outline),
        onTap: () => context.go('/categories/${category.id}'),
      ),
    );
  }
}
