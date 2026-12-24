import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/providers.dart';
import '../../domain/due_rules.dart';
import '../../domain/models.dart';
import '../common/async_views.dart';
import '../common/errors.dart';
import '../common/job_tile.dart';
import '../common/layout.dart';

/// Everyone who works on the home, with how to reach them.
class TradespeopleScreen extends ConsumerWidget {
  const TradespeopleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(contactsProvider);
    final completions = ref.watch(completionsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tradespeople'),
        actions: [
          if (isWide(context))
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.tonalIcon(
                onPressed: () => context.push('/records/tradespeople/new'),
                icon: const Icon(Icons.add),
                label: const Text('Add tradesperson'),
              ),
            ),
        ],
      ),
      floatingActionButton: phoneFab(
        context,
        FloatingActionButton.extended(
          heroTag: null,
          onPressed: () => context.push('/records/tradespeople/new'),
          icon: const Icon(Icons.add),
          label: const Text('Add tradesperson'),
        ),
      ),
      body: AsyncValuesView(
        values: [contacts],
        onRetry: () => ref.invalidate(contactsProvider),
        builder: (context) {
          final all = contacts.value!;
          if (all.isEmpty) {
            return const EmptyView(
              icon: Icons.engineering,
              title: 'No tradespeople yet',
              message:
                  'Keep the plumber, electrician and others here, then pick '
                  'who did each job when marking it done. Rebooking is then '
                  'one tap away.',
            );
          }
          final done = completions.value ?? const <Completion>[];
          Widget card(Contact contact) {
            final jobs = done.where((c) => c.contactId == contact.id).length;
            final theme = Theme.of(context);
            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              child: ListTile(
                title: Text(contact.name),
                subtitle: Text(
                  [
                    contact.trade,
                    if (jobs > 0) jobs == 1 ? '1 job' : '$jobs jobs',
                  ].where((s) => s.isNotEmpty).join('  ·  '),
                ),
                trailing: Row(
                  mainAxisSize: .min,
                  children: [
                    if (contact.phone.isNotEmpty)
                      IconButton(
                        tooltip: 'Call ${contact.name}',
                        icon: const Icon(Icons.phone_outlined),
                        onPressed: () =>
                            launchUrl(Uri(scheme: 'tel', path: contact.phone)),
                      ),
                    Icon(Icons.chevron_right, color: theme.colorScheme.outline),
                  ],
                ),
                onTap: () =>
                    context.push('/records/tradespeople/${contact.id}'),
              ),
            );
          }

          final active = all.where((c) => !c.isArchived).toList();
          final archived = all.where((c) => c.isArchived).toList();
          return ReadableWidth(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 96),
              children: [
                for (final c in active) card(c),
                if (archived.isNotEmpty)
                  ExpansionTile(
                    title: Text('Archived (${archived.length})'),
                    children: [for (final c in archived) card(c)],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// One tradesperson: contact details and the jobs they've done.
class TradespersonScreen extends ConsumerWidget {
  const TradespersonScreen({super.key, required this.contactId});

  final String contactId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(contactsProvider);
    final completions = ref.watch(completionsProvider);
    final jobs = ref.watch(jobsProvider);
    final contact = contacts.value?.where((c) => c.id == contactId).firstOrNull;

    return Scaffold(
      appBar: AppBar(title: Text(contact?.name ?? 'Tradesperson')),
      body: AsyncValuesView(
        values: [contacts, completions, jobs],
        onRetry: () => reloadAll(ref),
        builder: (context) {
          if (contact == null) {
            return const EmptyView(icon: Icons.search_off, title: 'Not found');
          }
          final theme = Theme.of(context);
          final jobsById = {for (final j in jobs.value!) j.id: j};
          final done = completions.value!
              .where((c) => c.contactId == contact.id)
              .toList();
          final spent = done.fold<double>(0, (s, c) => s + (c.cost ?? 0));
          return ReadableWidth(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (contact.trade.isNotEmpty)
                  Text(contact.trade, style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (contact.phone.isNotEmpty)
                      FilledButton.icon(
                        onPressed: () =>
                            launchUrl(Uri(scheme: 'tel', path: contact.phone)),
                        icon: const Icon(Icons.phone_outlined),
                        label: Text(contact.phone),
                      ),
                    if (contact.email.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () => launchUrl(
                          Uri(scheme: 'mailto', path: contact.email),
                        ),
                        icon: const Icon(Icons.email_outlined),
                        label: Text(contact.email),
                      ),
                  ],
                ),
                if (contact.notes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(contact.notes),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => context.push(
                        '/records/tradespeople/${contact.id}/edit',
                      ),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          await ref
                              .read(contactRepositoryProvider)
                              .setArchived(
                                contact.id,
                                archived: !contact.isArchived,
                              );
                          ref.invalidate(contactsProvider);
                        } catch (error) {
                          if (context.mounted) {
                            showErrorSnackBar(context, error);
                          }
                        }
                      },
                      icon: Icon(
                        contact.isArchived
                            ? Icons.unarchive_outlined
                            : Icons.archive_outlined,
                      ),
                      label: Text(contact.isArchived ? 'Restore' : 'Archive'),
                    ),
                  ],
                ),
                const Divider(height: 32),
                Text(
                  done.isEmpty
                      ? 'Work done'
                      : 'Work done  ·  ${done.length} '
                            '${done.length == 1 ? 'job' : 'jobs'}'
                            '${spent > 0 ? ', ${formatMoney(spent)}' : ''}',
                  style: theme.textTheme.titleSmall,
                ),
                if (done.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Pick them under "Who did it" when marking a job done.',
                    ),
                  ),
                for (final c in done)
                  ListTile(
                    contentPadding: .zero,
                    title: Text(jobsById[c.jobId]?.name ?? 'Unknown job'),
                    subtitle: Text(
                      [
                        formatShortDate(c.doneOn),
                        if (c.cost != null) formatMoney(c.cost!),
                      ].join('  ·  '),
                    ),
                    onTap: () => context.push('/jobs/${c.jobId}'),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Adds a tradesperson, or edits one when [contactId] is given.
class TradespersonFormScreen extends ConsumerStatefulWidget {
  const TradespersonFormScreen({super.key, this.contactId});

  final String? contactId;

  @override
  ConsumerState<TradespersonFormScreen> createState() =>
      _TradespersonFormScreenState();
}

class _TradespersonFormScreenState
    extends ConsumerState<TradespersonFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _trade = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _notes = TextEditingController();
  bool _loaded = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _trade, _phone, _email, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _load(Contact? contact) {
    if (_loaded) return;
    _loaded = true;
    if (contact == null) return;
    _name.text = contact.name;
    _trade.text = contact.trade;
    _phone.text = contact.phone;
    _email.text = contact.email;
    _notes.text = contact.notes;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final draft = ContactDraft(
      name: _name.text,
      trade: _trade.text,
      phone: _phone.text,
      email: _email.text,
      notes: _notes.text,
    );
    setState(() => _saving = true);
    try {
      final repository = ref.read(contactRepositoryProvider);
      final id = widget.contactId;
      if (id == null) {
        await repository.create(draft);
      } else {
        await repository.update(id, draft);
      }
      ref.invalidate(contactsProvider);
      if (mounted) context.pop();
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(contactsProvider);
    final editing = widget.contactId != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit tradesperson' : 'Add tradesperson'),
      ),
      body: AsyncValuesView(
        values: [contacts],
        onRetry: () => ref.invalidate(contactsProvider),
        builder: (context) {
          _load(
            contacts.value!.where((c) => c.id == widget.contactId).firstOrNull,
          );
          return Form(
            key: _formKey,
            child: ReadableWidth(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _name,
                    autofocus: !editing,
                    textCapitalization: .words,
                    decoration: const InputDecoration(
                      labelText: 'Name or business',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Give a name' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _trade,
                    textCapitalization: .sentences,
                    decoration: const InputDecoration(
                      labelText: 'Trade',
                      hintText: 'For example, Plumber',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _phone,
                    keyboardType: .phone,
                    decoration: const InputDecoration(labelText: 'Phone'),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _email,
                    keyboardType: .emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _notes,
                    minLines: 2,
                    maxLines: 6,
                    textCapitalization: .sentences,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                      hintText: 'Licence number, who to ask for, prices.',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(editing ? 'Save' : 'Add tradesperson'),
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
