import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/due_rules.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';
import '../categories/category_dialogs.dart';
import '../common/async_views.dart';
import '../common/errors.dart';
import '../common/job_tile.dart';

/// Adds a job, or edits one when [jobId] is given.
class JobFormScreen extends ConsumerWidget {
  const JobFormScreen({
    super.key,
    this.jobId,
    this.initialCategoryId,
    this.initialKind,
    this.initialAssetId,
  });

  final String? jobId;
  final String? initialCategoryId;

  /// 'repeating', 'seasonal', 'dated' or 'someday', to preselect the kind of
  /// job.
  final String? initialKind;

  /// An appliance to link the new job to.
  final String? initialAssetId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(jobsProvider);
    final categories = ref.watch(categoriesProvider);
    final editing = jobId != null;

    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit job' : 'Add job')),
      body: AsyncValuesView(
        values: [jobs, categories],
        onRetry: () => reloadAll(ref),
        builder: (context) {
          final job = editing
              ? jobs.value!.where((j) => j.id == jobId).firstOrNull
              : null;
          if (editing && job == null) {
            return const EmptyView(
              icon: Icons.search_off,
              title: 'Job not found',
            );
          }
          return _JobForm(
            original: job,
            initialCategoryId: initialCategoryId,
            initialKind: initialKind,
            initialAssetId: initialAssetId,
          );
        },
      ),
    );
  }
}

enum _Kind { repeating, seasonal, dated, someday }

class _JobForm extends ConsumerStatefulWidget {
  const _JobForm({
    this.original,
    this.initialCategoryId,
    this.initialKind,
    this.initialAssetId,
  });

  final Job? original;
  final String? initialCategoryId;
  final String? initialKind;
  final String? initialAssetId;

  @override
  ConsumerState<_JobForm> createState() => _JobFormState();
}

class _JobFormState extends ConsumerState<_JobForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _notes;
  late final TextEditingController _every;
  String? _categoryId;
  String? _assetId;
  late _Kind _kind;
  RepeatUnit _unit = RepeatUnit.week;
  late LocalDate _dueDate;
  Set<int> _months = {};
  Priority _priority = Priority.normal;
  WorkType _workType = WorkType.maintenance;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final job = widget.original;
    final today = ref.read(todayProvider);
    _name = TextEditingController(text: job?.name ?? '');
    _notes = TextEditingController(text: job?.notes ?? '');
    _categoryId = job?.categoryId ?? widget.initialCategoryId;
    _assetId = job?.assetId ?? widget.initialAssetId;
    _priority = job?.priority ?? Priority.normal;
    _workType = job?.workType ?? WorkType.maintenance;
    _dueDate = job?.dueDate ?? today;
    var every = 1;
    switch (job?.schedule) {
      case RepeatingSchedule(:final interval):
        _kind = _Kind.repeating;
        every = interval.every;
        _unit = interval.unit;
      case SeasonalSchedule(:final months):
        _kind = _Kind.seasonal;
        _months = months.toSet();
      case DatedSchedule():
        _kind = _Kind.dated;
      case SomedaySchedule():
        _kind = _Kind.someday;
      case null:
        _kind =
            _Kind.values
                .where((k) => k.name == widget.initialKind)
                .firstOrNull ??
            _Kind.someday;
    }
    _every = TextEditingController(text: '$every');
    // Rebuild to show or hide the "tidy capitals" suggestion.
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    _every.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate.toDateTime(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: _kind == _Kind.repeating ? 'Next due' : 'Due date',
    );
    if (picked != null) {
      setState(() => _dueDate = LocalDate.fromDateTime(picked));
    }
  }

  Future<void> _newCategory() async {
    final category = await createCategoryInteractively(context, ref);
    if (category != null && mounted) {
      setState(() => _categoryId = category.id);
    }
  }

  Schedule _schedule() {
    final today = ref.read(todayProvider);
    return switch (_kind) {
      _Kind.repeating => RepeatingSchedule(
        interval: RepeatInterval(int.parse(_every.text), _unit),
        nextDue: _dueDate,
      ),
      _Kind.seasonal => _seasonal(today),
      _Kind.dated => DatedSchedule(_dueDate),
      _Kind.someday => const SomedaySchedule(),
    };
  }

  /// Keeps an existing seasonal job's due date when its months still
  /// include it; otherwise starts from the next chosen month.
  SeasonalSchedule _seasonal(LocalDate today) {
    final months = _months.toList()..sort();
    final original = widget.original?.schedule;
    if (original is SeasonalSchedule &&
        months.contains(original.nextDue.month)) {
      return SeasonalSchedule(months: months, nextDue: original.nextDue);
    }
    return SeasonalSchedule(
      months: months,
      nextDue: firstSeasonDue(months, today),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final categoryId = _categoryId;
    if (categoryId == null) {
      showMessage(context, 'Choose a category, or add a new one.');
      return;
    }
    if (_kind == _Kind.seasonal && _months.isEmpty) {
      showMessage(context, 'Choose at least one month.');
      return;
    }
    final draft = JobDraft(
      name: _name.text,
      categoryId: categoryId,
      schedule: _schedule(),
      notes: _notes.text,
      priority: _priority,
      workType: _workType,
      assetId: _assetId,
    );
    setState(() => _saving = true);
    try {
      final repository = ref.read(jobRepositoryProvider);
      final original = widget.original;
      if (original == null) {
        final job = await repository.create(draft);
        ref.invalidate(jobsProvider);
        // Swap the form for the new job, so Back goes to the list.
        if (mounted) context.pushReplacement('/jobs/${job.id}');
      } else {
        await repository.update(original, draft);
        ref.invalidate(jobsProvider);
        if (mounted) context.pop();
      }
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final assets = (ref.watch(assetsProvider).value ?? const <Asset>[])
        .where((a) => !a.isArchived || a.id == _assetId)
        .toList();
    // A category deleted elsewhere can't stay selected.
    final selectedCategory = categories.any((c) => c.id == _categoryId)
        ? _categoryId
        : null;
    final finishedOneOff = widget.original?.isFinished ?? false;
    final tidied = toSentenceCase(_name.text);

    return Form(
      key: _formKey,
      child: ReadableWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              autofocus: widget.original == null,
              maxLength: 200,
              textCapitalization: .sentences,
              decoration: const InputDecoration(
                labelText: 'Job',
                hintText: 'For example, Clean gutters',
                helperText: 'Maintenance, a repair or a project.',
              ),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Give the job a name'
                  : null,
            ),
            if (tidied != null)
              Align(
                alignment: .centerLeft,
                child: TextButton.icon(
                  onPressed: () => _name.text = tidied,
                  icon: const Icon(Icons.spellcheck, size: 18),
                  label: Text('Use "$tidied"'),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: .start,
              children: [
                Expanded(
                  child: DropdownMenu<String>(
                    // Rebuilds the menu when a new category is chosen here.
                    key: ValueKey(selectedCategory),
                    initialSelection: selectedCategory,
                    label: const Text('Category'),
                    expandedInsets: .zero,
                    enableSearch: false,
                    requestFocusOnTap: false,
                    onSelected: (id) => setState(() => _categoryId = id),
                    dropdownMenuEntries: [
                      for (final c in categories)
                        DropdownMenuEntry(value: c.id, label: c.name),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: IconButton.filledTonal(
                    tooltip: 'New category',
                    onPressed: _newCategory,
                    icon: const Icon(Icons.create_new_folder_outlined),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text('Kind of work', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<WorkType>(
              showSelectedIcon: false,
              segments: [
                for (final type in WorkType.values)
                  ButtonSegment(value: type, label: Text(type.label)),
              ],
              selected: {_workType},
              onSelectionChanged: (s) => setState(() => _workType = s.single),
            ),
            const SizedBox(height: 16),
            Text('Priority', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<Priority>(
              showSelectedIcon: false,
              segments: [
                for (final p in Priority.values)
                  ButtonSegment(value: p, label: Text(p.label)),
              ],
              selected: {_priority},
              onSelectionChanged: (s) => setState(() => _priority = s.single),
            ),
            if (_priority == Priority.urgent)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Urgent jobs go to the top of Upcoming, even with no date.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 24),
            Text('When is it due?', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            if (finishedOneOff)
              const Text(
                'This one-off job is finished, so its schedule can\'t change.',
              )
            else ...[
              SegmentedButton<_Kind>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: _Kind.repeating, label: Text('Repeats')),
                  ButtonSegment(value: _Kind.seasonal, label: Text('Seasonal')),
                  ButtonSegment(value: _Kind.dated, label: Text('Once')),
                  ButtonSegment(value: _Kind.someday, label: Text('Anytime')),
                ],
                selected: {_kind},
                onSelectionChanged: (selected) =>
                    setState(() => _kind = selected.single),
              ),
              const SizedBox(height: 16),
              if (_kind == _Kind.repeating) ...[
                Row(
                  crossAxisAlignment: .start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 16, right: 12),
                      child: Text('Every'),
                    ),
                    SizedBox(
                      width: 80,
                      child: TextFormField(
                        controller: _every,
                        keyboardType: .number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        validator: (value) {
                          final n = int.tryParse(value ?? '');
                          return (n == null || n < 1 || n > 1000)
                              ? '1 or more'
                              : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownMenu<RepeatUnit>(
                        initialSelection: _unit,
                        expandedInsets: .zero,
                        enableSearch: false,
                        requestFocusOnTap: false,
                        onSelected: (unit) {
                          if (unit != null) setState(() => _unit = unit);
                        },
                        dropdownMenuEntries: [
                          for (final unit in RepeatUnit.values)
                            DropdownMenuEntry(value: unit, label: unit.plural),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Counted from the day it\'s done, not the day it was due.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (_kind == _Kind.seasonal) ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var m = 1; m <= 12; m++)
                      FilterChip(
                        label: Text(shortMonthNames[m - 1]),
                        selected: _months.contains(m),
                        onSelected: (on) => setState(
                          () => on ? _months.add(m) : _months.remove(m),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _months.isEmpty
                      ? 'Pick the months it should be done in, such as '
                            'October before storm season.'
                      : 'Due from the 1st of ${describeMonths(_months.toList()..sort())}, '
                            'with a reminder that day.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (_kind == _Kind.repeating || _kind == _Kind.dated)
                ListTile(
                  contentPadding: .zero,
                  leading: const Icon(Icons.event_outlined),
                  title: Text(
                    _kind == _Kind.repeating ? 'Next due' : 'Due date',
                  ),
                  subtitle: Text(formatShortDate(_dueDate)),
                  trailing: TextButton(
                    onPressed: _pickDueDate,
                    child: const Text('Change'),
                  ),
                ),
              if (_kind == _Kind.someday)
                Text(
                  'No due date. It waits on the Anytime list.',
                  style: theme.textTheme.bodySmall,
                ),
            ],
            if (assets.isNotEmpty) ...[
              const SizedBox(height: 24),
              DropdownMenu<String?>(
                key: ValueKey('asset-$_assetId'),
                initialSelection: _assetId,
                label: const Text('Appliance (optional)'),
                expandedInsets: .zero,
                enableSearch: false,
                requestFocusOnTap: false,
                onSelected: (id) => setState(() => _assetId = id),
                dropdownMenuEntries: [
                  const DropdownMenuEntry(value: null, label: 'None'),
                  for (final a in assets)
                    DropdownMenuEntry(value: a.id, label: a.name),
                ],
              ),
            ],
            const SizedBox(height: 24),
            TextFormField(
              controller: _notes,
              minLines: 3,
              maxLines: 8,
              textCapitalization: .sentences,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(widget.original == null ? 'Add job' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }
}
