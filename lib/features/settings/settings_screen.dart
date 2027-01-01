import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/settings.dart';
import '../common/async_views.dart';
import '../common/errors.dart';
import 'sample_job.dart';
import 'settings_sections.dart';

/// Light or dark mode, what the app is for, the sample job, and signing out.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _addingSample = false;

  Future<void> _addSample() async {
    setState(() => _addingSample = true);
    try {
      final jobId = await addSampleJob(ref);
      if (mounted) context.pushReplacement('/jobs/$jobId');
    } catch (error) {
      if (mounted) {
        setState(() => _addingSample = false);
        showErrorSnackBar(context, error);
      }
    }
  }

  Future<void> _signOut({bool everywhere = false}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(everywhere ? 'Sign out everywhere?' : 'Sign out?'),
        content: everywhere
            ? const Text(
                'Signs out every phone and computer, including this one. Use '
                'it if a device is lost. A device that is open now can keep '
                'working for up to an hour.',
              )
            : null,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(authRepositoryProvider).signOut(everywhere: everywhere);
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    }
    if (mounted) refreshAllData(ref);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mode = ref.watch(themeModeProvider);
    final email = ref.watch(authRepositoryProvider).email;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ReadableWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Appearance', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Light'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Dark'),
                ),
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto_outlined),
                  label: Text('Device'),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (selected) =>
                  ref.read(themeModeProvider.notifier).set(selected.single),
            ),
            const SizedBox(height: 4),
            Text(
              '"Device" follows your phone or computer\'s own setting.',
              style: theme.textTheme.bodySmall,
            ),
            const Divider(height: 40),
            const RemindersSection(),
            const Divider(height: 40),
            const ToolsSection(),
            const Divider(height: 40),
            Text('What belongs here', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            const _ScopeCard(),
            const Divider(height: 40),
            Text('Sample job', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Text(
              'Adds "$sampleJobName" with three past services, notes, '
              'photos and a PDF invoice, to show what a job\'s history '
              'looks like. Archive it from the job when you\'re done; like '
              'all history, it isn\'t deleted.',
            ),
            const SizedBox(height: 12),
            Align(
              alignment: .centerLeft,
              child: FilledButton.tonalIcon(
                onPressed: _addingSample ? null : _addSample,
                icon: _addingSample
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome_outlined),
                label: Text(
                  _addingSample ? 'Adding sample job…' : 'Add sample job',
                ),
              ),
            ),
            const Divider(height: 40),
            Text('Account', style: theme.textTheme.titleSmall),
            ListTile(
              contentPadding: .zero,
              leading: const Icon(Icons.account_circle_outlined),
              title: Text(email ?? 'Signed in'),
              trailing: OutlinedButton.icon(
                onPressed: _signOut,
                icon: const Icon(Icons.logout),
                label: const Text('Sign out'),
              ),
            ),
            Align(
              alignment: .centerLeft,
              child: TextButton(
                onPressed: () => _signOut(everywhere: true),
                child: const Text('Sign out everywhere'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A plain statement of what the app is for: maintenance, repairs and
/// projects, but not everyday chores.
class _ScopeCard extends StatelessWidget {
  const _ScopeCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: .zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: .start,
          children: [
            const Text(
              'Maintenance that keeps the house working, safe and in good '
              'condition, repairs when something breaks, and projects that '
              'improve it. A good test for maintenance: would skipping it '
              'lead to damage, a repair bill, a safety risk or a voided '
              'warranty?',
            ),
            const SizedBox(height: 12),
            Text(
              'Belongs: clean gutters, test smoke alarms, fix a leaking tap, '
              'rebuild the stairs, install ceiling fans.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Doesn\'t: vacuuming, mopping, wiping benches, everyday '
              'tidying. Those are chores; keep them in a to-do app.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
