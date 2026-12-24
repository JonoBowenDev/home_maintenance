import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/models.dart';
import '../common/async_views.dart';
import '../common/job_tile.dart';

/// Searches job names and notes, history notes, appliances and
/// tradespeople.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  String _query = '';

  bool _has(String text) => text.toLowerCase().contains(_query);

  @override
  Widget build(BuildContext context) {
    final jobs = ref.watch(jobsProvider);
    final categories = ref.watch(categoriesProvider);
    final completions = ref.watch(completionsProvider);
    final assets = ref.watch(assetsProvider).value ?? const <Asset>[];
    final contacts = ref.watch(contactsProvider).value ?? const <Contact>[];
    final today = ref.watch(todayProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Search jobs, notes, appliances, tradespeople',
            border: InputBorder.none,
          ),
          onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
        ),
      ),
      body: AsyncValuesView(
        values: [jobs, categories, completions],
        onRetry: () => reloadAll(ref),
        builder: (context) {
          if (_query.length < 2) {
            return const EmptyView(
              icon: Icons.search,
              title: 'Type to search',
              message: 'For example "gutter", "anode" or a plumber\'s name.',
            );
          }
          final byId = {for (final c in categories.value!) c.id: c};
          final jobsById = {for (final j in jobs.value!) j.id: j};
          final contactNames = {for (final c in contacts) c.id: c.name};
          final foundJobs =
              jobs.value!.where((j) => _has(j.name) || _has(j.notes)).toList()
                ..sort((a, b) {
                  // Jobs still to do first.
                  if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
                  return a.name.toLowerCase().compareTo(b.name.toLowerCase());
                });
          final foundHistory = completions.value!
              .where(
                (c) => _has(c.notes) || _has(contactNames[c.contactId] ?? ''),
              )
              .toList();
          final foundAssets = assets
              .where(
                (a) =>
                    _has(a.name) ||
                    _has(a.make) ||
                    _has(a.model) ||
                    _has(a.serialNumber) ||
                    _has(a.notes),
              )
              .toList();
          final foundContacts = contacts
              .where(
                (c) =>
                    _has(c.name) ||
                    _has(c.trade) ||
                    _has(c.phone) ||
                    _has(c.notes),
              )
              .toList();

          if (foundJobs.isEmpty &&
              foundHistory.isEmpty &&
              foundAssets.isEmpty &&
              foundContacts.isEmpty) {
            return const EmptyView(icon: Icons.search_off, title: 'No matches');
          }

          return ReadableWidth(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (foundJobs.isNotEmpty) ...[
                  const SectionHeader('Jobs'),
                  for (final job in foundJobs)
                    JobTile(
                      job: job,
                      today: today,
                      category: byId[job.categoryId],
                      quickActions: false,
                    ),
                ],
                if (foundHistory.isNotEmpty) ...[
                  const SectionHeader('History'),
                  for (final c in foundHistory)
                    ListTile(
                      leading: const Icon(Icons.check_circle_outline),
                      title: Text(jobsById[c.jobId]?.name ?? 'Unknown job'),
                      subtitle: Text(
                        '${formatShortDate(c.doneOn)}  ·  ${c.notes}',
                        maxLines: 2,
                        overflow: .ellipsis,
                      ),
                      onTap: () => context.push('/jobs/${c.jobId}'),
                    ),
                ],
                if (foundAssets.isNotEmpty) ...[
                  const SectionHeader('Appliances'),
                  for (final a in foundAssets)
                    ListTile(
                      leading: const Icon(Icons.heat_pump),
                      title: Text(a.name),
                      subtitle: Text(
                        [a.make, a.model].where((s) => s.isNotEmpty).join(' '),
                      ),
                      onTap: () => context.push('/records/appliances/${a.id}'),
                    ),
                ],
                if (foundContacts.isNotEmpty) ...[
                  const SectionHeader('Tradespeople'),
                  for (final c in foundContacts)
                    ListTile(
                      leading: const Icon(Icons.engineering),
                      title: Text(c.name),
                      subtitle: Text(c.trade),
                      onTap: () =>
                          context.push('/records/tradespeople/${c.id}'),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
