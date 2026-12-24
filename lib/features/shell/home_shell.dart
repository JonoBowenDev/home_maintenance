import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/due_rules.dart';
import '../common/layout.dart';
import '../jobs/job_screen.dart';

const _destinations = [
  (
    icon: Icons.event_note_outlined,
    selected: Icons.event_note,
    label: 'Upcoming',
  ),
  (icon: Icons.checklist_outlined, selected: Icons.checklist, label: 'Anytime'),
  (icon: Icons.folder_outlined, selected: Icons.folder, label: 'Categories'),
  (icon: Icons.history_outlined, selected: Icons.history, label: 'History'),
  (
    icon: Icons.inventory_2_outlined,
    selected: Icons.inventory_2,
    label: 'Records',
  ),
];

/// The frame around the main screens: a bottom bar on a phone; on a
/// computer a side rail holding Add job, Search and Settings, and on a wide
/// screen a panel showing the job picked in the list.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _select(int index) => navigationShell.goBranch(
    index,
    // Tapping the current tab again goes back to its first screen.
    initialLocation: index == navigationShell.currentIndex,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final overdue =
        ref
            .watch(jobsProvider)
            .value
            ?.where((j) => isOverdue(j, today))
            .length ??
        0;

    Widget icon(int index, IconData data) {
      final shown = Icon(data);
      if (index != 0 || overdue == 0) return shown;
      return Badge.count(count: overdue, child: shown);
    }

    if (!isWide(context)) {
      return Scaffold(
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _select,
          destinations: [
            for (final (i, d) in _destinations.indexed)
              NavigationDestination(
                icon: icon(i, d.icon),
                selectedIcon: icon(i, d.selected),
                label: d.label,
              ),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: _select,
            labelType: .all,
            leading: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FloatingActionButton(
                // Several screens stay alive at once, so buttons must not
                // share the default hero tag.
                heroTag: null,
                elevation: 0,
                tooltip: 'Add job',
                onPressed: () => context.push('/jobs/new'),
                child: const Icon(Icons.add),
              ),
            ),
            trailingAtBottom: true,
            trailing: const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Column(children: [SearchButton(), SettingsButton()]),
            ),
            destinations: [
              for (final (i, d) in _destinations.indexed)
                NavigationRailDestination(
                  icon: icon(i, d.icon),
                  selectedIcon: icon(i, d.selected),
                  label: Text(d.label),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: navigationShell),
          if (isTwoPane(context)) ...[
            const VerticalDivider(width: 1),
            const SizedBox(width: 480, child: _JobPane()),
          ],
        ],
      ),
    );
  }
}

/// The job picked in a list, shown beside it on a wide screen.
class _JobPane extends ConsumerWidget {
  const _JobPane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobId = ref.watch(selectedJobIdProvider);
    final exists =
        jobId != null &&
        (ref.watch(jobsProvider).value?.any((j) => j.id == jobId) ?? false);
    if (!exists) {
      final theme = Theme.of(context);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: .min,
            children: [
              Icon(
                Icons.touch_app_outlined,
                size: 48,
                color: theme.colorScheme.outline,
              ),
              const SizedBox(height: 12),
              Text(
                'Pick a job to see it here',
                style: theme.textTheme.titleMedium,
              ),
            ],
          ),
        ),
      );
    }
    return JobScreen(
      key: ValueKey(jobId),
      jobId: jobId,
      onClose: () => ref.read(selectedJobIdProvider.notifier).select(null),
    );
  }
}
