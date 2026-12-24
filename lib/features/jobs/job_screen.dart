import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/due_rules.dart';
import '../../domain/models.dart';
import '../common/async_views.dart';
import '../common/attachments.dart';
import '../common/category_icons.dart';
import '../common/errors.dart';
import '../common/file_drop_zone.dart';
import '../common/job_tile.dart';
import 'mark_done_sheet.dart';

/// One job: its details, a Mark as done button, photos and files, and its
/// timeline.
class JobScreen extends ConsumerWidget {
  const JobScreen({super.key, required this.jobId});

  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(jobsProvider);
    final categories = ref.watch(categoriesProvider);
    final completions = ref.watch(completionsProvider);
    final attachments = ref.watch(attachmentsProvider);
    final today = ref.watch(todayProvider);

    final job = jobs.value?.where((j) => j.id == jobId).firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(job?.name ?? 'Job'),
        leading: BackButton(
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
      ),
      body: AsyncValuesView(
        values: [jobs, categories, completions, attachments],
        onRetry: () => reloadAll(ref),
        builder: (context) {
          if (job == null) {
            return const EmptyView(
              icon: Icons.search_off,
              title: 'Job not found',
            );
          }
          final theme = Theme.of(context);
          final category = categories.value!
              .where((c) => c.id == job.categoryId)
              .firstOrNull;
          final history = completions.value!
              .where((c) => c.jobId == job.id)
              .toList();
          final jobFiles = attachments.value!
              .where((a) => a.jobId == job.id && a.completionId == null)
              .toList();
          final due = job.dueDate;

          // Photos and files dragged onto the page are kept with the job.
          return FileDropZone(
            label: 'Drop to attach to this job',
            onFiles: (files) => uploadAll(ref, jobId: job.id, files: files),
            child: ReadableWidth(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  if (job.isArchived)
                    _Banner(
                      icon: Icons.archive_outlined,
                      text:
                          'Archived. It is off your lists, but its history is '
                          'kept.',
                      action: FilledButton.tonalIcon(
                        onPressed: () => _toggleArchived(context, ref, job),
                        icon: const Icon(Icons.unarchive_outlined),
                        label: const Text('Restore'),
                      ),
                    ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (category != null)
                        _CategoryChip(
                          category: category,
                          categories: categories.value!,
                          onMove: (target) => _move(context, ref, job, target),
                        ),
                      Chip(
                        avatar: Icon(
                          job.schedule is RepeatingSchedule
                              ? Icons.repeat
                              : Icons.event_outlined,
                          size: 18,
                        ),
                        label: Text(describeSchedule(job.schedule)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (job.finishedOn case final finished?)
                    Text(
                      'Finished ${formatShortDate(finished)}',
                      style: theme.textTheme.titleMedium,
                    )
                  else if (due != null && !job.isArchived)
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: .center,
                      children: [
                        Text(
                          describeDue(due, today),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: due < today ? theme.colorScheme.error : null,
                          ),
                        ),
                        Text(
                          formatShortDate(due),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    )
                  else if (due == null)
                    Text('No due date', style: theme.textTheme.titleMedium),
                  if (job.notes.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(job.notes),
                  ],
                  const SizedBox(height: 16),
                  // The main action, full width right under when the job is
                  // due: easy to see, and easy to reach with a thumb.
                  if (job.isActive) ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () => showMarkDoneSheet(context, job),
                        icon: const Icon(Icons.check),
                        label: const Text('Mark as done'),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => context.push('/jobs/${job.id}/edit'),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit'),
                      ),
                      if (!job.isArchived)
                        OutlinedButton.icon(
                          onPressed: () => _toggleArchived(context, ref, job),
                          icon: const Icon(Icons.archive_outlined),
                          label: const Text('Archive'),
                        ),
                    ],
                  ),
                  const Divider(height: 32),
                  Text('Photos and files', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  AttachmentGallery(attachments: jobFiles),
                  if (jobFiles.isNotEmpty) const SizedBox(height: 8),
                  AddAttachmentButtons(jobId: job.id),
                  if (canDragFiles(context))
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Or drag photos and files from a folder onto this page.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  const Divider(height: 32),
                  Text('History', style: theme.textTheme.titleSmall),
                  if (history.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('Not done yet.'),
                    ),
                  for (final completion in history)
                    _TimelineEntry(
                      completion: completion,
                      attachments: attachments.value!
                          .where((a) => a.completionId == completion.id)
                          .toList(),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _move(
    BuildContext context,
    WidgetRef ref,
    Job job,
    Category target,
  ) async {
    if (target.id == job.categoryId) return;
    try {
      // Only the category changes: the due date and history stay as they are.
      final draft = job.toDraft();
      await ref
          .read(jobRepositoryProvider)
          .update(
            job,
            JobDraft(
              name: draft.name,
              categoryId: target.id,
              schedule: draft.schedule,
              notes: draft.notes,
            ),
          );
      ref.invalidate(jobsProvider);
      if (context.mounted) showMessage(context, 'Moved to ${target.name}.');
    } catch (error) {
      if (context.mounted) showErrorSnackBar(context, error);
    }
  }

  Future<void> _toggleArchived(
    BuildContext context,
    WidgetRef ref,
    Job job,
  ) async {
    // Archiving takes a job off every list, so check first: it is easy to
    // tap by mistake. Restoring needs no check.
    if (!job.isArchived) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Archive ${job.name}?'),
          content: const Text(
            'It leaves your lists, but its history is kept. You can restore '
            'it later from its category, under Archived.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Archive'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    if (!context.mounted) return;
    try {
      await ref
          .read(jobRepositoryProvider)
          .setArchived(job.id, archived: !job.isArchived);
      ref.invalidate(jobsProvider);
      if (context.mounted) {
        showMessage(
          context,
          job.isArchived ? 'Restored.' : 'Archived. Its history is kept.',
        );
      }
    } catch (error) {
      if (context.mounted) showErrorSnackBar(context, error);
    }
  }
}

/// The job's category. Tap it to move the job to a different one.
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.category,
    required this.categories,
    required this.onMove,
  });

  final Category category;
  final List<Category> categories;
  final ValueChanged<Category> onMove;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        for (final option in categories)
          MenuItemButton(
            leadingIcon: Icon(iconFor(option)),
            trailingIcon: option.id == category.id
                ? const Icon(Icons.check)
                : null,
            onPressed: () => onMove(option),
            child: Text(option.name),
          ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: 'Move to another category',
        child: ActionChip(
          avatar: Icon(iconFor(category), size: 18),
          label: Row(
            mainAxisSize: .min,
            children: [
              Text(category.name),
              const Icon(Icons.arrow_drop_down, size: 18),
            ],
          ),
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.secondaryContainer,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, color: scheme.onSecondaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(color: scheme.onSecondaryContainer),
              ),
            ),
            if (action case final action?) ...[
              const SizedBox(width: 8),
              action,
            ],
          ],
        ),
      ),
    );
  }
}

class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({required this.completion, required this.attachments});

  final Completion completion;
  final List<Attachment> attachments;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: .start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 12),
            child: Icon(
              Icons.check_circle,
              size: 20,
              color: theme.colorScheme.primary,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              children: [
                Text(
                  formatShortDate(completion.doneOn),
                  style: theme.textTheme.titleSmall,
                ),
                if (completion.notes.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(completion.notes),
                ],
                if (attachments.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  AttachmentGallery(attachments: attachments),
                ],
              ],
            ),
          ),
          AddAttachmentButtons(
            jobId: completion.jobId,
            completionId: completion.id,
            compact: true,
          ),
        ],
      ),
    );
  }
}
