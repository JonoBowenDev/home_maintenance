import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';
import '../common/async_views.dart';
import '../common/attachments.dart';
import '../common/category_icons.dart';
import '../common/errors.dart';
import '../common/file_drop_zone.dart';
import '../common/job_tile.dart';
import '../common/layout.dart';
import 'date_field.dart';

/// How a warranty stands on [today], in words, and whether to highlight it.
(String, bool) warrantyStatus(Asset asset, LocalDate today) {
  final until = asset.warrantyUntil;
  if (until == null) return ('No warranty recorded', false);
  if (until < today) return ('Warranty ended ${formatShortDate(until)}', false);
  final days = today.daysUntil(until);
  if (days <= 90) return ('Warranty ends in $days days', true);
  return ('Under warranty to ${formatShortDate(until)}', false);
}

/// Every appliance, with its warranty.
class AppliancesScreen extends ConsumerWidget {
  const AppliancesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assets = ref.watch(assetsProvider);
    final today = ref.watch(todayProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Appliances and warranties'),
        actions: [
          if (isWide(context))
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.tonalIcon(
                onPressed: () => context.push('/records/appliances/new'),
                icon: const Icon(Icons.add),
                label: const Text('Add appliance'),
              ),
            ),
        ],
      ),
      floatingActionButton: phoneFab(
        context,
        FloatingActionButton.extended(
          heroTag: null,
          onPressed: () => context.push('/records/appliances/new'),
          icon: const Icon(Icons.add),
          label: const Text('Add appliance'),
        ),
      ),
      body: AsyncValuesView(
        values: [assets],
        onRetry: () => ref.invalidate(assetsProvider),
        builder: (context) {
          final active = assets.value!.where((a) => !a.isArchived).toList();
          final archived = assets.value!.where((a) => a.isArchived).toList();
          if (assets.value!.isEmpty) {
            return const EmptyView(
              icon: Icons.heat_pump,
              title: 'No appliances yet',
              message:
                  'Keep the make, model, serial number, warranty and manual '
                  'for things like the hot water system, air conditioner and '
                  'dishwasher. You\'ll get an email a month before a '
                  'warranty ends.',
            );
          }
          Widget card(Asset asset) {
            final (status, warn) = warrantyStatus(asset, today);
            final theme = Theme.of(context);
            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              child: ListTile(
                title: Text(asset.name),
                subtitle: Text(
                  [
                    [
                      asset.make,
                      asset.model,
                    ].where((s) => s.isNotEmpty).join(' '),
                    status,
                  ].where((s) => s.isNotEmpty).join('\n'),
                  style: warn
                      ? TextStyle(color: theme.colorScheme.error)
                      : null,
                ),
                trailing: Icon(
                  Icons.chevron_right,
                  color: theme.colorScheme.outline,
                ),
                onTap: () => context.push('/records/appliances/${asset.id}'),
              ),
            );
          }

          return ReadableWidth(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 96),
              children: [
                for (final asset in active) card(asset),
                if (archived.isNotEmpty)
                  ExpansionTile(
                    title: Text('Archived (${archived.length})'),
                    children: [for (final asset in archived) card(asset)],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// One appliance: details, warranty, manuals and receipts, and its jobs.
class ApplianceScreen extends ConsumerWidget {
  const ApplianceScreen({super.key, required this.assetId});

  final String assetId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assets = ref.watch(assetsProvider);
    final jobs = ref.watch(jobsProvider);
    final categories = ref.watch(categoriesProvider);
    final attachments = ref.watch(attachmentsProvider);
    final today = ref.watch(todayProvider);
    final asset = assets.value?.where((a) => a.id == assetId).firstOrNull;

    return Scaffold(
      appBar: AppBar(title: Text(asset?.name ?? 'Appliance')),
      body: AsyncValuesView(
        values: [assets, jobs, categories, attachments],
        onRetry: () => reloadAll(ref),
        builder: (context) {
          if (asset == null) {
            return const EmptyView(
              icon: Icons.search_off,
              title: 'Appliance not found',
            );
          }
          final theme = Theme.of(context);
          final category = categories.value!
              .where((c) => c.id == asset.categoryId)
              .firstOrNull;
          final linked =
              jobs.value!.where((j) => j.assetId == asset.id).toList()
                ..sort((a, b) => a.name.compareTo(b.name));
          final files = attachments.value!
              .where((a) => a.assetId == asset.id)
              .toList();
          final (status, warn) = warrantyStatus(asset, today);

          Widget row(String label, String value) => value.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: .start,
                    children: [
                      SizedBox(
                        width: 120,
                        child: Text(
                          label,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Expanded(child: SelectableText(value)),
                    ],
                  ),
                );

          return FileDropZone(
            label: 'Drop to keep with this appliance',
            onFiles: (picked) =>
                uploadAll(ref, assetId: asset.id, files: picked),
            child: ReadableWidth(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (asset.isArchived)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text('Archived.'),
                    ),
                  Text(
                    status,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: warn ? theme.colorScheme.error : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (category != null) row('Category', category.name),
                  row('Make', asset.make),
                  row('Model', asset.model),
                  row('Serial number', asset.serialNumber),
                  row(
                    'Bought',
                    asset.purchasedOn == null
                        ? ''
                        : formatShortDate(asset.purchasedOn!),
                  ),
                  if (asset.notes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(asset.notes),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => context.push(
                          '/records/appliances/${asset.id}/edit',
                        ),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _toggleArchived(context, ref, asset),
                        icon: Icon(
                          asset.isArchived
                              ? Icons.unarchive_outlined
                              : Icons.archive_outlined,
                        ),
                        label: Text(asset.isArchived ? 'Restore' : 'Archive'),
                      ),
                    ],
                  ),
                  const Divider(height: 32),
                  Text(
                    'Manuals, receipts and photos',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  AttachmentGallery(attachments: files),
                  if (files.isNotEmpty) const SizedBox(height: 8),
                  AddAttachmentButtons(assetId: asset.id),
                  const Divider(height: 32),
                  Row(
                    children: [
                      Expanded(
                        child: Text('Jobs', style: theme.textTheme.titleSmall),
                      ),
                      TextButton.icon(
                        onPressed: () => context.push(
                          Uri(
                            path: '/jobs/new',
                            queryParameters: {
                              'assetId': asset.id,
                              'categoryId': ?asset.categoryId,
                              'kind': 'repeating',
                            },
                          ).toString(),
                        ),
                        icon: const Icon(Icons.add),
                        label: const Text('Add a job'),
                      ),
                    ],
                  ),
                  if (linked.isEmpty)
                    const Text('No jobs linked yet, such as a yearly service.'),
                  for (final job in linked)
                    JobTile(job: job, today: today, quickActions: false),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _toggleArchived(
    BuildContext context,
    WidgetRef ref,
    Asset asset,
  ) async {
    try {
      await ref
          .read(assetRepositoryProvider)
          .setArchived(asset.id, archived: !asset.isArchived);
      ref.invalidate(assetsProvider);
    } catch (error) {
      if (context.mounted) showErrorSnackBar(context, error);
    }
  }
}

/// Adds an appliance, or edits one when [assetId] is given.
class ApplianceFormScreen extends ConsumerStatefulWidget {
  const ApplianceFormScreen({super.key, this.assetId});

  final String? assetId;

  @override
  ConsumerState<ApplianceFormScreen> createState() =>
      _ApplianceFormScreenState();
}

class _ApplianceFormScreenState extends ConsumerState<ApplianceFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _make = TextEditingController();
  final _model = TextEditingController();
  final _serial = TextEditingController();
  final _notes = TextEditingController();
  String? _categoryId;
  LocalDate? _purchasedOn;
  LocalDate? _warrantyUntil;
  bool _loaded = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _make, _model, _serial, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _load(Asset? asset) {
    if (_loaded) return;
    _loaded = true;
    if (asset == null) return;
    _name.text = asset.name;
    _make.text = asset.make;
    _model.text = asset.model;
    _serial.text = asset.serialNumber;
    _notes.text = asset.notes;
    _categoryId = asset.categoryId;
    _purchasedOn = asset.purchasedOn;
    _warrantyUntil = asset.warrantyUntil;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final draft = AssetDraft(
      name: _name.text,
      categoryId: _categoryId,
      make: _make.text,
      model: _model.text,
      serialNumber: _serial.text,
      purchasedOn: _purchasedOn,
      warrantyUntil: _warrantyUntil,
      notes: _notes.text,
    );
    setState(() => _saving = true);
    try {
      final repository = ref.read(assetRepositoryProvider);
      final id = widget.assetId;
      if (id == null) {
        final asset = await repository.create(draft);
        ref.invalidate(assetsProvider);
        if (mounted) context.pushReplacement('/records/appliances/${asset.id}');
      } else {
        await repository.update(id, draft);
        ref.invalidate(assetsProvider);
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
    final assets = ref.watch(assetsProvider);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final editing = widget.assetId != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit appliance' : 'Add appliance')),
      body: AsyncValuesView(
        values: [assets],
        onRetry: () => ref.invalidate(assetsProvider),
        builder: (context) {
          _load(assets.value!.where((a) => a.id == widget.assetId).firstOrNull);
          return Form(
            key: _formKey,
            child: ReadableWidth(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _name,
                    autofocus: !editing,
                    textCapitalization: .sentences,
                    decoration: const InputDecoration(
                      labelText: 'Appliance',
                      hintText: 'For example, Hot water system',
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Give it a name'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  DropdownMenu<String?>(
                    initialSelection: _categoryId,
                    label: const Text('Category (optional)'),
                    expandedInsets: .zero,
                    enableSearch: false,
                    requestFocusOnTap: false,
                    onSelected: (id) => setState(() => _categoryId = id),
                    dropdownMenuEntries: [
                      const DropdownMenuEntry(value: null, label: 'None'),
                      for (final c in categories)
                        DropdownMenuEntry(
                          value: c.id,
                          label: c.name,
                          leadingIcon: Icon(iconFor(c)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _make,
                          textCapitalization: .words,
                          decoration: const InputDecoration(labelText: 'Make'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _model,
                          decoration: const InputDecoration(labelText: 'Model'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _serial,
                    decoration: const InputDecoration(
                      labelText: 'Serial number',
                    ),
                  ),
                  const SizedBox(height: 8),
                  DateFieldTile(
                    label: 'Bought',
                    value: _purchasedOn,
                    onChanged: (d) => setState(() => _purchasedOn = d),
                  ),
                  DateFieldTile(
                    label: 'Warranty ends',
                    value: _warrantyUntil,
                    onChanged: (d) => setState(() => _warrantyUntil = d),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _notes,
                    minLines: 2,
                    maxLines: 6,
                    textCapitalization: .sentences,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(editing ? 'Save' : 'Add appliance'),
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
