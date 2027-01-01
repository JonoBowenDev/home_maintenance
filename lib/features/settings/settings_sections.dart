import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/due_rules.dart';
import '../common/errors.dart';

/// The weekly email switch and the private calendar feed link.
class RemindersSection extends ConsumerWidget {
  const RemindersSection({super.key});

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() action,
  ) async {
    try {
      await action();
      ref.invalidate(userSettingsProvider);
    } catch (error) {
      if (context.mounted) showErrorSnackBar(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(userSettingsProvider);
    final repository = ref.read(userSettingsRepositoryProvider);

    return Column(
      crossAxisAlignment: .start,
      children: [
        Text('Reminders and calendar', style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        Text(
          'A daily email at 8 am lists anything due that day. These add to '
          'it.',
          style: theme.textTheme.bodySmall,
        ),
        settings.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: LinearProgressIndicator(),
          ),
          error: (error, _) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(friendlyError(error)),
          ),
          data: (s) {
            final token = s.calendarToken;
            final url = token == null
                ? null
                : repository.calendarFeedUrl(token);
            return Column(
              crossAxisAlignment: .start,
              children: [
                SwitchListTile(
                  contentPadding: .zero,
                  title: const Text('Weekly email'),
                  subtitle: const Text(
                    'Sunday at 8 am: what\'s coming up this week, and urgent '
                    'jobs with no date.',
                  ),
                  value: s.weeklyEmail,
                  onChanged: (on) =>
                      _run(context, ref, () => repository.setWeeklyEmail(on)),
                ),
                const SizedBox(height: 8),
                Text('Calendar feed', style: theme.textTheme.bodyLarge),
                const SizedBox(height: 4),
                Text(
                  url == null
                      ? 'Off. Turn it on to show your due jobs in your '
                            'phone\'s calendar. It makes a private link, and '
                            'anyone with that link can see your job names, '
                            'dates, categories and priorities.'
                      : 'Show your due jobs in your phone\'s calendar. On an '
                            'iPhone: Settings > Apps > Calendar > Calendar Accounts > '
                            'Add Account > Other > Add Subscribed Calendar, then paste '
                            'this link. Keep it private: anyone with it can see your '
                            'job names, dates, categories and priorities.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                if (url == null)
                  FilledButton.tonalIcon(
                    onPressed: () =>
                        _run(context, ref, repository.resetCalendarToken),
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: const Text('Turn on calendar feed'),
                  )
                else ...[
                  SelectableText(
                    url,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: url));
                          if (context.mounted) {
                            showMessage(context, 'Calendar link copied.');
                          }
                        },
                        icon: const Icon(Icons.copy),
                        label: const Text('Copy link'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Make a new link?'),
                              content: const Text(
                                'The old link stops working, so any calendar '
                                'using it needs the new one.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(context).pop(false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.of(context).pop(true),
                                  child: const Text('Make new link'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed == true && context.mounted) {
                            await _run(
                              context,
                              ref,
                              repository.resetCalendarToken,
                            );
                          }
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Make new link'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _run(context, ref, repository.turnOffCalendarFeed),
                        icon: const Icon(Icons.link_off),
                        label: const Text('Turn off'),
                      ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Starter jobs and tidying job names into sentence case.
class ToolsSection extends ConsumerWidget {
  const ToolsSection({super.key});

  Future<void> _tidyNames(BuildContext context, WidgetRef ref) async {
    final jobs = await ref.read(jobsProvider.future);
    final changes = [
      for (final job in jobs)
        if (toSentenceCase(job.name) case final tidied?) (job, tidied),
    ];
    if (!context.mounted) return;
    if (changes.isEmpty) {
      showMessage(context, 'All job names are already in sentence case.');
      return;
    }
    final chosen = {for (final (job, _) in changes) job.id};
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Tidy job names'),
          content: SizedBox(
            width: 480,
            child: ListView(
              shrinkWrap: true,
              children: [
                const Text(
                  'Only the first word keeps its capital. Untick any with a '
                  'name that should stay capitalised, like a brand or place.',
                ),
                const SizedBox(height: 8),
                for (final (job, tidied) in changes)
                  CheckboxListTile(
                    contentPadding: .zero,
                    value: chosen.contains(job.id),
                    onChanged: (on) => setState(
                      () => on == true
                          ? chosen.add(job.id)
                          : chosen.remove(job.id),
                    ),
                    title: Text(tidied),
                    subtitle: Text('Was: ${job.name}'),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Rename'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final repository = ref.read(jobRepositoryProvider);
      var count = 0;
      for (final (job, tidied) in changes) {
        if (!chosen.contains(job.id)) continue;
        await repository.update(job, job.toDraft().copyWith(name: tidied));
        count++;
      }
      ref.invalidate(jobsProvider);
      if (context.mounted) {
        showMessage(context, 'Renamed $count ${count == 1 ? 'job' : 'jobs'}.');
      }
    } catch (error) {
      if (context.mounted) showErrorSnackBar(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: .start,
      children: [
        Text('Tools', style: theme.textTheme.titleSmall),
        ListTile(
          contentPadding: .zero,
          leading: const Icon(Icons.playlist_add_check),
          title: const Text('Add common jobs'),
          subtitle: const Text('A starter list with sensible timing.'),
          onTap: () => context.push('/starter-jobs'),
        ),
        ListTile(
          contentPadding: .zero,
          leading: const Icon(Icons.spellcheck),
          title: const Text('Tidy job names'),
          subtitle: const Text(
            '"Rebuild Rear Stairs" becomes "Rebuild rear stairs".',
          ),
          onTap: () => _tidyNames(context, ref),
        ),
      ],
    );
  }
}
