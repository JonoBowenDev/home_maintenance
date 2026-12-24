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
import '../common/file_drop_zone.dart';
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
  final _cost = TextEditingController();
  String? _contactId;
  final List<PickedFile> _files = [];
  bool _saving = false;

  @override
  void dispose() {
    _notes.dispose();
    _cost.dispose();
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
      setState(() => _files.addAll(picked));
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    }
  }

  Future<void> _addFile() async {
    try {
      final picked = await pickAnyFile();
      if (picked != null) setState(() => _files.add(picked));
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    }
  }

  void _cancel() => Navigator.of(context).pop(false);

  /// The cost typed in, or null if blank. Accepts "$1,250.50".
  double? get _costValue {
    final text = _cost.text.replaceAll(RegExp(r'[$,\s]'), '');
    return text.isEmpty ? null : double.tryParse(text);
  }

  Future<void> _save() async {
    if (_cost.text.trim().isNotEmpty && _costValue == null) {
      showMessage(context, 'Enter the cost as a number, such as 165.50.');
      return;
    }
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final completionId = await ref
          .read(jobRepositoryProvider)
          .complete(
            widget.job,
            doneOn: _doneOn,
            details: CompletionDetails(
              notes: _notes.text,
              contactId: _contactId,
              cost: _costValue,
            ),
          );
      ref
        ..invalidate(jobsProvider)
        ..invalidate(completionsProvider);
      // The job is recorded now. If photos fail, don't record it twice:
      // say so and let them be added from the job's history instead.
      String? uploadProblem;
      if (_files.isNotEmpty) {
        try {
          await uploadAll(
            ref,
            jobId: widget.job.id,
            completionId: completionId,
            files: _files,
          );
        } catch (error) {
          uploadProblem = friendlyError(error);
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
            uploadProblem == null
                ? summary
                : '$summary Some files didn\'t upload ($uploadProblem). '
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
    final contacts = (ref.watch(contactsProvider).value ?? const <Contact>[])
        .where((c) => !c.isArchived)
        .toList();
    return FileDropZone(
      label: 'Drop to add to this record',
      enabled: !_saving,
      onFiles: (files) async => setState(() => _files.addAll(files)),
      child: Padding(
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
              Row(
                crossAxisAlignment: .start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: .start,
                      children: [
                        Text('Mark as done', style: theme.textTheme.titleLarge),
                        const SizedBox(height: 4),
                        Text(widget.job.name, style: theme.textTheme.bodyLarge),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: _saving ? null : _cancel,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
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
                  hintText: 'What was done and any parts used.',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: .start,
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownMenu<String?>(
                      initialSelection: _contactId,
                      enabled: !_saving,
                      label: const Text('Who did it'),
                      expandedInsets: .zero,
                      enableSearch: false,
                      requestFocusOnTap: false,
                      onSelected: (id) => setState(() => _contactId = id),
                      dropdownMenuEntries: [
                        const DropdownMenuEntry(value: null, label: 'Me'),
                        for (final c in contacts)
                          DropdownMenuEntry(
                            value: c.id,
                            label: c.trade.isEmpty
                                ? c.name
                                : '${c.name} (${c.trade})',
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _cost,
                      enabled: !_saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Cost (optional)',
                        prefixText: '\$ ',
                      ),
                    ),
                  ),
                ],
              ),
              if (contacts.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Add tradespeople under Records to pick who did it.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: .center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _addPhotos,
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: const Text('Add photos'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _addFile,
                    icon: const Icon(Icons.attach_file),
                    label: const Text('Add file'),
                  ),
                  if (_files.isNotEmpty)
                    Text(
                      _files.length == 1
                          ? '1 file added'
                          : '${_files.length} files added',
                    ),
                ],
              ),
              if (canDragFiles(context))
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Or drag photos and files from a folder onto this panel.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: .end,
                children: [
                  TextButton(
                    onPressed: _saving ? null : _cancel,
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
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
            ],
          ),
        ),
      ),
    );
  }
}
