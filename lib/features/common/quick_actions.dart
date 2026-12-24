import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/due_rules.dart';
import '../../domain/models.dart';
import 'errors.dart';
import 'job_tile.dart';

/// How long Undo is offered before a quick action is saved.
const undoWindow = Duration(seconds: 5);

/// Ticks [job] off as done today, from a list. It disappears at once, but
/// is only saved once the Undo message closes, because history is never
/// deleted: undoing must mean it was never recorded.
Future<void> quickComplete(BuildContext context, Job job) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final today = container.read(todayProvider);
  final message = switch (planCompletion(job, today)) {
    RescheduleOutcome(:final nextDue) =>
      'Done: ${job.name}. Next due ${formatShortDate(nextDue)}.',
    FinishOutcome() => 'Done: ${job.name}.',
  };
  await _deferred(context, container, job, message, () async {
    await container.read(jobRepositoryProvider).complete(job, doneOn: today);
    container
      ..invalidate(jobsProvider)
      ..invalidate(completionsProvider);
  });
}

/// Pushes [job] back without marking it done.
Future<void> snoozeJob(BuildContext context, Job job, Snooze snooze) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final today = container.read(todayProvider);
  final newDue = snoozedDue(job, snooze, today);
  if (newDue == null) return;
  final draft = job.toDraft().copyWith(
    schedule: job.schedule.withDueDate(newDue),
  );
  await _deferred(
    context,
    container,
    job,
    'Pushed back to ${formatShortDate(newDue)}.',
    () async {
      await container.read(jobRepositoryProvider).update(job, draft);
      container.invalidate(jobsProvider);
    },
  );
}

Future<void> _deferred(
  BuildContext context,
  ProviderContainer container,
  Job job,
  String message,
  Future<void> Function() save,
) async {
  final pending = container.read(pendingJobIdsProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  pending.add(job.id);
  // A message already showing closes now, which saves its action.
  messenger.hideCurrentSnackBar();
  final reason = await messenger
      .showSnackBar(
        SnackBar(
          content: Text(message),
          duration: undoWindow,
          // With an action, snack bars otherwise stay until tapped.
          persist: false,
          action: SnackBarAction(label: 'Undo', onPressed: () {}),
        ),
      )
      .closed;
  if (reason == SnackBarClosedReason.action) {
    pending.remove(job.id);
    return;
  }
  try {
    await save();
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(friendlyError(error))));
  } finally {
    pending.remove(job.id);
  }
}

/// [jobs] without the ones waiting for Undo.
List<Job> withoutPending(WidgetRef ref, Iterable<Job> jobs) {
  final pending = ref.watch(pendingJobIdsProvider);
  return [
    for (final job in jobs)
      if (!pending.contains(job.id)) job,
  ];
}
