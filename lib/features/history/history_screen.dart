import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../common/async_views.dart';
import '../common/attachments.dart';
import '../common/job_tile.dart';
import '../shell/home_shell.dart';

/// Everything that has been done, newest first, across all jobs (archived
/// ones included). Can be narrowed to one category.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  /// Null shows every category.
  String? _categoryId;

  @override
  Widget build(BuildContext context) {
    final completions = ref.watch(completionsProvider);
    final jobs = ref.watch(jobsProvider);
    final categories = ref.watch(categoriesProvider);
    final attachments = ref.watch(attachmentsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: const [SettingsButton()],
      ),
      body: AsyncValuesView(
        values: [completions, jobs, categories, attachments],
        onRetry: () => reloadAll(ref),
        builder: (context) {
          final jobsById = {for (final j in jobs.value!) j.id: j};
          final categoryNames = {
            for (final c in categories.value!) c.id: c.name,
          };
          final shown = completions.value!.where((completion) {
            if (_categoryId == null) return true;
            return jobsById[completion.jobId]?.categoryId == _categoryId;
          }).toList();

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
                          DropdownMenuEntry(value: c.id, label: c.name),
                      ],
                    ),
                  ),
                  if (shown.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 48),
                      child: EmptyView(
                        icon: Icons.history,
                        title: 'Nothing done yet',
                        message:
                            'When you mark a job as done, it shows here '
                            'for good.',
                      ),
                    ),
                  for (final completion in shown)
                    Builder(
                      builder: (context) {
                        final job = jobsById[completion.jobId];
                        final photos = attachments.value!
                            .where((a) => a.completionId == completion.id)
                            .toList();
                        return Card(
                          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                          clipBehavior: .antiAlias,
                          child: InkWell(
                            onTap: job == null
                                ? null
                                : () => context.push('/jobs/${job.id}'),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: .start,
                                children: [
                                  Text(
                                    job?.name ?? 'Unknown job',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      formatShortDate(completion.doneOn),
                                      ?categoryNames[job?.categoryId],
                                    ].join(' · '),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                  if (completion.notes.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(completion.notes),
                                  ],
                                  if (photos.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    AttachmentGallery(attachments: photos),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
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
