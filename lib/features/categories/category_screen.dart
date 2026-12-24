import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';
import '../common/async_views.dart';
import '../common/category_icons.dart';
import '../common/errors.dart';
import '../common/job_tile.dart';
import '../common/layout.dart';
import 'category_dialogs.dart';
import 'icon_picker.dart';

/// All the jobs in one category: to do, finished and archived.
class CategoryScreen extends ConsumerWidget {
  const CategoryScreen({super.key, required this.categoryId});

  final String categoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    final jobs = ref.watch(jobsProvider);
    final today = ref.watch(todayProvider);

    final category = categories.value
        ?.where((c) => c.id == categoryId)
        .firstOrNull;
    final inCategory =
        jobs.value?.where((j) => j.categoryId == categoryId).toList() ??
        const <Job>[];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            if (category != null) ...[
              // Tap the icon to choose a different one.
              Tooltip(
                message: 'Change icon',
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => changeCategoryIcon(context, ref, category),
                  child: CategoryAvatar(category, radius: 16),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Flexible(child: Text(category?.name ?? 'Category')),
          ],
        ),
        // Visible buttons rather than a hidden ⋮ menu.
        actions: [
          if (category != null) ...[
            if (isWide(context))
              IconButton(
                tooltip: 'Add job here',
                icon: const Icon(Icons.add),
                onPressed: () =>
                    context.push('/jobs/new?categoryId=$categoryId'),
              ),
            IconButton(
              tooltip: 'Change icon',
              icon: const Icon(Icons.interests_outlined),
              onPressed: () => changeCategoryIcon(context, ref, category),
            ),
            IconButton(
              tooltip: 'Rename category',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _rename(context, ref, category),
            ),
            IconButton(
              tooltip: 'Delete category',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(context, ref, category, inCategory),
            ),
          ],
        ],
      ),
      floatingActionButton: category == null
          ? null
          : phoneFab(
              context,
              FloatingActionButton.extended(
                // Several tabs stay alive at once, so their buttons must not
                // share the default hero tag.
                heroTag: null,
                onPressed: () =>
                    context.push('/jobs/new?categoryId=$categoryId'),
                icon: const Icon(Icons.add),
                label: const Text('Add job'),
              ),
            ),
      body: AsyncValuesView(
        values: [categories, jobs],
        onRetry: () => reloadAll(ref),
        builder: (context) {
          if (category == null) {
            return const EmptyView(
              icon: Icons.folder_off_outlined,
              title: 'Category not found',
            );
          }
          return _JobSections(jobs: inCategory, today: today);
        },
      ),
    );
  }

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    Category category,
  ) async {
    final name = await askCategoryName(
      context,
      title: 'Rename category',
      action: 'Save',
      initial: category.name,
    );
    if (name == null || name == category.name) return;
    try {
      await ref.read(categoryRepositoryProvider).rename(category.id, name);
      ref.invalidate(categoriesProvider);
    } catch (error) {
      if (context.mounted) showErrorSnackBar(context, error);
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Category category,
    List<Job> jobs,
  ) async {
    if (jobs.isNotEmpty) {
      // History is kept for good, so archived and finished jobs count too.
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Can\'t delete yet'),
          content: Text(
            '${category.name} still has ${jobs.length} '
            '${jobs.length == 1 ? 'job' : 'jobs'}, including finished and '
            'archived ones. Move them first: open each job and tap its '
            'category to pick another.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${category.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(categoryRepositoryProvider).delete(category.id);
      ref.invalidate(categoriesProvider);
      if (context.mounted) context.go('/categories');
    } catch (error) {
      if (context.mounted) showErrorSnackBar(context, error);
    }
  }
}

class _JobSections extends StatelessWidget {
  const _JobSections({required this.jobs, required this.today});

  final List<Job> jobs;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    int byName(Job a, Job b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());

    final dated = jobs.where((j) => j.isActive && j.dueDate != null).toList()
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
    final someday = jobs.where((j) => j.isActive && j.dueDate == null).toList()
      ..sort(byName);
    final finished = jobs.where((j) => !j.isArchived && j.isFinished).toList()
      ..sort((a, b) => b.finishedOn!.compareTo(a.finishedOn!));
    final archived = jobs.where((j) => j.isArchived).toList()..sort(byName);

    if (jobs.isEmpty) {
      return const EmptyView(
        icon: Icons.checklist_outlined,
        title: 'No jobs here yet',
        message: 'Add the first job for this category.',
      );
    }

    return ReadableWidth(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          if (dated.isNotEmpty) ...[
            const SectionHeader('Scheduled'),
            for (final job in dated) JobTile(job: job, today: today),
          ],
          if (someday.isNotEmpty) ...[
            const SectionHeader('Anytime'),
            for (final job in someday) JobTile(job: job, today: today),
          ],
          if (dated.isEmpty && someday.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Nothing to do here right now.'),
            ),
          if (finished.isNotEmpty)
            ExpansionTile(
              title: Text('Finished (${finished.length})'),
              children: [
                for (final job in finished) JobTile(job: job, today: today),
              ],
            ),
          if (archived.isNotEmpty)
            ExpansionTile(
              title: Text('Archived (${archived.length})'),
              children: [
                for (final job in archived) JobTile(job: job, today: today),
              ],
            ),
        ],
      ),
    );
  }
}
