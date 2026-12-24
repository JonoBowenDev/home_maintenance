import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/due_rules.dart';
import '../../domain/models.dart';
import '../anytime/work_type_filter.dart';
import '../common/async_views.dart';
import '../common/attachments.dart';
import '../common/category_icons.dart';
import '../common/job_tile.dart';
import '../common/layout.dart';

/// Everything that has been done, newest first and grouped by month, across
/// all jobs (archived ones included). Can be narrowed to one category or one
/// kind of work.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  /// Null shows every category.
  String? _categoryId;
  WorkType? _type;

  @override
  Widget build(BuildContext context) {
    final completions = ref.watch(completionsProvider);
    final jobs = ref.watch(jobsProvider);
    final categories = ref.watch(categoriesProvider);
    final attachments = ref.watch(attachmentsProvider);
    final contacts = ref.watch(contactsProvider);

    return Scaffold(
      appBar: mainAppBar(context, title: 'History'),
      body: AsyncValuesView(
        values: [completions, jobs, categories, attachments],
        onRetry: () => reloadAll(ref),
        builder: (context) {
          final theme = Theme.of(context);
          final jobsById = {for (final j in jobs.value!) j.id: j};
          final categoriesById = {for (final c in categories.value!) c.id: c};
          final contactsById = {
            for (final c in contacts.value ?? const <Contact>[]) c.id: c,
          };
          final shown = completions.value!.where((completion) {
            final job = jobsById[completion.jobId];
            if (_categoryId != null && job?.categoryId != _categoryId) {
              return false;
            }
            return _type == null || job?.workType == _type;
          }).toList();

          // Newest first, with a heading for each month.
          final children = <Widget>[];
          String? month;
          for (final completion in shown) {
            final thisMonth = formatMonthYear(completion.doneOn);
            if (thisMonth != month) {
              month = thisMonth;
              final inMonth = shown.where(
                (c) => formatMonthYear(c.doneOn) == thisMonth,
              );
              final spent = inMonth.fold<double>(
                0,
                (sum, c) => sum + (c.cost ?? 0),
              );
              children.add(
                SectionHeader(
                  spent > 0
                      ? '$thisMonth  ·  ${formatMoney(spent)}'
                      : thisMonth,
                ),
              );
            }
            final job = jobsById[completion.jobId];
            children.add(
              _HistoryCard(
                completion: completion,
                job: job,
                category: categoriesById[job?.categoryId],
                contact: contactsById[completion.contactId],
                files: attachments.value!
                    .where((a) => a.completionId == completion.id)
                    .toList(),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => reloadAll(ref),
            child: ReadableWidth(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: DropdownMenu<String?>(
                      initialSelection: _categoryId,
                      label: const Text('Category'),
                      expandedInsets: .zero,
                      onSelected: (id) => setState(() => _categoryId = id),
                      dropdownMenuEntries: [
                        const DropdownMenuEntry(
                          value: null,
                          label: 'All categories',
                        ),
                        for (final c in categories.value!)
                          DropdownMenuEntry(
                            value: c.id,
                            label: c.name,
                            leadingIcon: Icon(iconFor(c)),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: WorkTypeFilter(
                      selected: _type,
                      onChanged: (t) => setState(() => _type = t),
                    ),
                  ),
                  if (shown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 48),
                      child: EmptyView(
                        icon: Icons.history,
                        title: completions.value!.isEmpty
                            ? 'Nothing done yet'
                            : 'Nothing matches',
                        message: completions.value!.isEmpty
                            ? 'When you mark a job as done, it shows here for '
                                  'good.'
                            : null,
                      ),
                    ),
                  ...children,
                  if (shown.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Export the whole record as a PDF from Records.',
                        style: theme.textTheme.bodySmall,
                        textAlign: .center,
                      ),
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

class _HistoryCard extends ConsumerWidget {
  const _HistoryCard({
    required this.completion,
    required this.job,
    required this.category,
    required this.contact,
    required this.files,
  });

  final Completion completion;
  final Job? job;
  final Category? category;
  final Contact? contact;
  final List<Attachment> files;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final job = this.job;
    final category = this.category;
    final cost = completion.cost;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      clipBehavior: .antiAlias,
      child: InkWell(
        onTap: job == null
            ? null
            : () {
                if (isTwoPane(context)) {
                  ref.read(selectedJobIdProvider.notifier).select(job.id);
                } else {
                  context.push('/jobs/${job.id}');
                }
              },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              Row(
                crossAxisAlignment: .start,
                children: [
                  Expanded(
                    child: Text(
                      job?.name ?? 'Unknown job',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: .w500,
                      ),
                    ),
                  ),
                  if (cost != null)
                    Text(formatMoney(cost), style: theme.textTheme.titleSmall),
                ],
              ),
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: formatShortDate(completion.doneOn)),
                    if (category != null) ...[
                      const TextSpan(text: '  ·  '),
                      WidgetSpan(
                        alignment: .middle,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(
                            iconFor(category),
                            size: 16,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      TextSpan(text: category.name),
                    ],
                    if (contact case final contact?)
                      TextSpan(text: '  ·  By ${contact.name}'),
                  ],
                ),
                style: muted,
              ),
              if (completion.notes.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(completion.notes),
              ],
              if (files.isNotEmpty) ...[
                const SizedBox(height: 12),
                AttachmentGallery(attachments: files),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
