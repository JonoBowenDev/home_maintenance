import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/models.dart';
import '../../domain/starter_jobs.dart';
import '../common/async_views.dart';
import '../common/category_icons.dart';
import '../common/errors.dart';

/// A list of common maintenance jobs to tick and add in one go, each put in
/// the matching category (created if missing).
class StarterJobsScreen extends ConsumerStatefulWidget {
  const StarterJobsScreen({super.key});

  @override
  ConsumerState<StarterJobsScreen> createState() => _StarterJobsScreenState();
}

class _StarterJobsScreenState extends ConsumerState<StarterJobsScreen> {
  final _chosen = <StarterJob>{};
  bool _saving = false;

  /// The category a starter job goes in: one already picked or guessed as
  /// that kind of place, else one with the same name.
  Category? _existingFor(StarterPlace place, List<Category> categories) =>
      categories
          .where(
            (c) =>
                (c.iconKey ?? guessCategoryIcon(c.name).key) == place.iconKey ||
                c.name.toLowerCase() == place.name.toLowerCase(),
          )
          .firstOrNull;

  Future<void> _add() async {
    setState(() => _saving = true);
    try {
      final today = ref.read(todayProvider);
      final categoryRepository = ref.read(categoryRepositoryProvider);
      final jobRepository = ref.read(jobRepositoryProvider);
      final categories = [...await ref.read(categoriesProvider.future)];
      for (final starter in starterJobs.where(_chosen.contains)) {
        var category = _existingFor(starter.place, categories);
        if (category == null) {
          category = await categoryRepository.create(
            starter.place.name,
            iconKey: starter.place.iconKey,
          );
          categories.add(category);
        }
        await jobRepository.create(
          JobDraft(
            name: starter.name,
            categoryId: category.id,
            schedule: starter.scheduleFrom(today),
            notes: starter.notes,
            workType: starter.workType,
          ),
        );
      }
      final count = _chosen.length;
      ref
        ..invalidate(categoriesProvider)
        ..invalidate(jobsProvider);
      if (mounted) {
        showMessage(
          context,
          'Added $count ${count == 1 ? 'job' : 'jobs'}. Change any timing '
          'from the job itself.',
        );
        context.canPop() ? context.pop() : context.go('/');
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
    final jobs = ref.watch(jobsProvider);
    final categories = ref.watch(categoriesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Add common jobs')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: _chosen.isEmpty || _saving ? null : _add,
            child: Text(
              _chosen.isEmpty
                  ? 'Tick the jobs that apply'
                  : 'Add ${_chosen.length} '
                        '${_chosen.length == 1 ? 'job' : 'jobs'}',
            ),
          ),
        ),
      ),
      body: AsyncValuesView(
        values: [jobs, categories],
        onRetry: () => reloadAll(ref),
        builder: (context) {
          final theme = Theme.of(context);
          final existingNames = {
            for (final j in jobs.value!) j.name.toLowerCase(),
          };
          return ReadableWidth(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    'Tick what applies to your home. Timing suits south-east '
                    'Queensland, with storm season from October. Repeating '
                    'jobs start a week from today.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                for (final place in StarterPlace.values) ...[
                  SectionHeader(
                    place.name,
                    icon: categoryIconOptionFor(place.iconKey)?.icon,
                  ),
                  for (final starter in starterJobs.where(
                    (s) => s.place == place,
                  ))
                    if (existingNames.contains(starter.name.toLowerCase()))
                      ListTile(
                        enabled: false,
                        leading: const Icon(Icons.check),
                        title: Text(starter.name),
                        subtitle: const Text('Already added'),
                      )
                    else
                      CheckboxListTile(
                        controlAffinity: .leading,
                        value: _chosen.contains(starter),
                        onChanged: _saving
                            ? null
                            : (on) => setState(
                                () => on == true
                                    ? _chosen.add(starter)
                                    : _chosen.remove(starter),
                              ),
                        title: Text(starter.name),
                        subtitle: Text(
                          [
                            starter.timing,
                            starter.notes,
                          ].where((s) => s.isNotEmpty).join('. '),
                        ),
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
