import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/due_rules.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';
import '../../services/file_picking.dart';
import '../../services/picked_file.dart';
import '../common/attachments.dart';
import '../common/errors.dart';
import '../common/job_tile.dart';

/// Opens the "Mark as done" sheet. Returns true if the job was recorded.
Future<bool> showMarkDoneSheet(BuildContext context, Job job) async {
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => _MarkDoneSheet(job: job),
  );
  return done ?? false;
}

class _MarkDoneSheet extends ConsumerStatefulWidget {
  const _MarkDoneSheet({required this.job});

  final Job job;

  @override
  ConsumerState<_MarkDoneSheet> createState() => _MarkDoneSheetState();
}

class _MarkDoneSheetState extends ConsumerState<_MarkDoneSheet> {
  late LocalDate _doneOn = ref.read(todayProvider);
  final _notes = TextEditingController();
  final List<PickedFile> _photos = [];
  bool _saving = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: _doneOn.toDateTime(),
      firstDate: DateTime(2000),
      // A job can't be done in the future.
      lastDate: today.toDateTime(),
      helpText: 'Date it was done',
    );
    if (picked != null) {
      setState(() => _doneOn = LocalDate.fromDateTime(picked));
    }
  }

  Future<void> _addPhotos() async {
    try {
      final picked = await pickPhotos();
      setState(() => _photos.addAll(picked));
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final completionId = await ref
          .read(jobRepositoryProvider)
          .complete(widget.job, doneOn: _doneOn, notes: _notes.text);
      ref
        ..invalidate(jobsProvider)
        ..invalidate(completionsProvider);
      // The job is recorded now. If photos fail, don't record it twice:
      // say so and let them be added from the job's history instead.
      String? photoProblem;
      if (_photos.isNotEmpty) {
        try {
          await uploadAll(
            ref,
            jobId: widget.job.id,
            completionId: completionId,
            files: _photos,
          );
        } catch (error) {
          photoProblem = friendlyError(error);
        }
      }
      final outcome = planCompletion(widget.job, _doneOn);
      final summary = switch (outcome) {
        RescheduleOutcome(:final nextDue) =>
          'Done. Next due ${formatShortDate(nextDue)}.',
        FinishOutcome() => 'Done. It\'s kept in the history.',
      };
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            photoProblem == null
                ? summary
                : '$summary Some photos didn\'t upload ($photoProblem). '
                      'Add them from the job\'s history.',
          ),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final outcome = planCompletion(widget.job, _doneOn);
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            Text('Mark as done', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(widget.job.name, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: .zero,
              leading: const Icon(Icons.event_available_outlined),
              title: const Text('Done on'),
              subtitle: Text(formatShortDate(_doneOn)),
              trailing: TextButton(
                onPressed: _saving ? null : _pickDate,
                child: const Text('Change'),
              ),
            ),
            if (outcome case RescheduleOutcome(:final nextDue))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Next due ${formatShortDate(nextDue)}',
                  style: TextStyle(color: theme.colorScheme.primary),
                ),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _notes,
              enabled: !_saving,
              minLines: 2,
              maxLines: 5,
              textCapitalization: .sentences,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                hintText: 'What was done, parts used, who did it',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _saving ? null : _addPhotos,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Add photos'),
                ),
                const SizedBox(width: 12),
                if (_photos.isNotEmpty)
                  Text(
                    _photos.length == 1
                        ? '1 photo'
                        : '${_photos.length} photos',
                  ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(_saving ? 'Saving…' : 'Done'),
            ),
          ],
        ),
      ),
    );
  }
}
