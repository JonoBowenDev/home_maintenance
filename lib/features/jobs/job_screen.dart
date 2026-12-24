import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/due_rules.dart';
import '../../domain/local_date.dart';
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
///
/// Full screen on a phone. On a wide screen it can also sit in a panel
/// beside a list, with [onClose] instead of a back button.
class JobScreen extends ConsumerWidget {
  const JobScreen({super.key, required this.jobId, this.onClose});

  final String jobId;

  /// Set when shown in the side panel: closes it.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(jobsProvider);
    final categories = ref.watch(categoriesProvider);
    final completions = ref.watch(completionsProvider);
    final attachments = ref.watch(attachmentsProvider);
    final assets = ref.watch(assetsProvider);
    final contacts = ref.watch(contactsProvider);
    final today = ref.watch(todayProvider);

    final job = jobs.value?.where((j) => j.id == jobId).firstOrNull;
    final close = onClose;

    return Scaffold(
      appBar: AppBar(
        title: Text(job?.name ?? 'Job'),
        automaticallyImplyLeading: false,
        leading: close != null
            ? IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: close,
              )
            : BackButton(
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go('/'),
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
          final asset = assets.value
              ?.where((a) => a.id == job.assetId)
              .firstOrNull;
          final contactsById = {
            for (final c in contacts.value ?? const <Contact>[]) c.id: c,
          };
          final history = completions.value!
              .where((c) => c.jobId == job.id)
              .toList();
          final spent = history.fold<double>(
            0,
            (sum, c) => sum + (c.cost ?? 0),
          );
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
                        avatar: Icon(switch (job.schedule) {
                          RepeatingSchedule() => Icons.repeat,
                          SeasonalSchedule() => Icons.wb_sunny_outlined,
                          _ => Icons.event_outlined,
                        }, size: 18),
                        label: Text(describeSchedule(job.schedule)),
                      ),
                      if (job.priority != Priority.normal && job.isActive)
                        Chip(
                          avatar: Icon(
                            Icons.flag,
                            size: 18,
                            color: job.priority == Priority.urgent
                                ? theme.colorScheme.error
                                : theme.colorScheme.tertiary,
                          ),
                          label: Text(job.priority.label),
                        ),
                      if (job.workType != WorkType.maintenance)
                        Chip(
                          avatar: Icon(
                            job.workType == WorkType.repair
                                ? Icons.build_outlined
                                : Icons.construction_outlined,
                            size: 18,
                          ),
                          label: Text(job.workType.label),
                        ),
                      if (asset != null)
                        ActionChip(
                          avatar: const Icon(Icons.heat_pump, size: 18),
                          label: Text(asset.name),
                          tooltip: 'Open appliance',
                          onPressed: () =>
                              context.push('/records/appliances/${asset.id}'),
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
                          describeJobDue(job, today)!,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: isOverdue(job, today)
                                ? theme.colorScheme.error
                                : null,
                          ),
                        ),
                        if (job.schedule is! SeasonalSchedule)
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
                      if (job.isActive && due != null)
                        _PushBackButton(
                          onPicked: (newDue) =>
                              _pushBack(context, ref, job, newDue),
                          job: job,
                          today: today,
                        ),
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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'History',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      if (history.isNotEmpty)
                        Text(
                          [
                            history.length == 1
                                ? 'Done once'
                                : 'Done ${history.length} times',
                            if (spent > 0) '${formatMoney(spent)} spent',
                          ].join(' · '),
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                  if (history.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('Not done yet.'),
                    ),
                  for (final completion in history)
                    _TimelineEntry(
                      completion: completion,
                      contact: contactsById[completion.contactId],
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
      await ref
          .read(jobRepositoryProvider)
          .update(job, job.toDraft().copyWith(categoryId: target.id));
      ref.invalidate(jobsProvider);
      if (context.mounted) showMessage(context, 'Moved to ${target.name}.');
    } catch (error) {
      if (context.mounted) showErrorSnackBar(context, error);
    }
  }

  Future<void> _pushBack(
    BuildContext context,
    WidgetRef ref,
    Job job,
    LocalDate newDue,
  ) async {
    try {
      await ref
          .read(jobRepositoryProvider)
          .update(
            job,
            job.toDraft().copyWith(schedule: job.schedule.withDueDate(newDue)),
          );
      ref.invalidate(jobsProvider);
      if (context.mounted) {
        showMessage(context, 'Pushed back to ${formatShortDate(newDue)}.');
      }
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

/// "Push back": move the due date later without marking the job done.
class _PushBackButton extends StatelessWidget {
  const _PushBackButton({
    required this.job,
    required this.today,
    required this.onPicked,
  });

  final Job job;
  final LocalDate today;
  final ValueChanged<LocalDate> onPicked;

  Future<void> _pickDate(BuildContext context) async {
    final due = job.dueDate!;
    final from = due < today ? today : due;
    final picked = await showDatePicker(
      context: context,
      initialDate: from.addDays(7).toDateTime(),
      firstDate: today.toDateTime(),
      lastDate: DateTime(2100),
      helpText: 'Push back to',
    );
    if (picked != null) onPicked(LocalDate.fromDateTime(picked));
  }

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        for (final snooze in Snooze.values)
          MenuItemButton(
            onPressed: () => onPicked(snoozedDue(job, snooze, today)!),
            child: Text(snooze.label),
          ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.event_outlined),
          onPressed: () => _pickDate(context),
          child: const Text('Pick a date'),
        ),
      ],
      builder: (context, controller, _) => OutlinedButton.icon(
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: const Icon(Icons.snooze),
        label: const Text('Push back'),
      ),
    );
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
  const _TimelineEntry({
    required this.completion,
    required this.attachments,
    this.contact,
  });

  final Completion completion;
  final List<Attachment> attachments;
  final Contact? contact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final contact = this.contact;
    final cost = completion.cost;
    final details = [
      if (contact != null) 'By ${contact.name}',
      if (cost != null) formatMoney(cost),
    ];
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
                if (details.isNotEmpty)
                  Text(
                    details.join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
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
