import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/local_date.dart';
import '../domain/models.dart';
import 'repositories.dart';

// Repositories. main.dart overrides these with the Supabase versions; tests
// override them with in-memory fakes.

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => throw UnimplementedError('Overridden in main.dart'),
);

final categoryRepositoryProvider = Provider<CategoryRepository>(
  (ref) => throw UnimplementedError('Overridden in main.dart'),
);

final jobRepositoryProvider = Provider<JobRepository>(
  (ref) => throw UnimplementedError('Overridden in main.dart'),
);

final attachmentRepositoryProvider = Provider<AttachmentRepository>(
  (ref) => throw UnimplementedError('Overridden in main.dart'),
);

/// Today's date on this device. Tests override it with a fixed date.
final todayProvider = Provider<LocalDate>(
  (ref) => LocalDate.fromDateTime(DateTime.now()),
);

// Data. There is one user with a modest number of jobs, so each list is
// loaded whole and screens filter it. After a change, invalidate the list
// that changed and every screen watching it reloads.

final categoriesProvider = FutureProvider<List<Category>>(
  (ref) => ref.watch(categoryRepositoryProvider).fetchAll(),
);

/// Every job, including finished and archived ones.
final jobsProvider = FutureProvider<List<Job>>(
  (ref) => ref.watch(jobRepositoryProvider).fetchAll(),
);

/// Every completion, newest first.
final completionsProvider = FutureProvider<List<Completion>>(
  (ref) => ref.watch(jobRepositoryProvider).fetchCompletions(),
);

final attachmentsProvider = FutureProvider<List<Attachment>>(
  (ref) => ref.watch(attachmentRepositoryProvider).fetchAll(),
);

/// A short-lived link to view an attached file.
final attachmentUrlProvider = FutureProvider.autoDispose.family<String, String>(
  (ref, storagePath) =>
      ref.watch(attachmentRepositoryProvider).viewUrl(storagePath),
);

/// Reloads everything, such as after signing in or out.
void refreshAllData(WidgetRef ref) {
  ref
    ..invalidate(categoriesProvider)
    ..invalidate(jobsProvider)
    ..invalidate(completionsProvider)
    ..invalidate(attachmentsProvider)
    ..invalidate(todayProvider);
}

/// Reloads everything and waits for the jobs, for pull-to-refresh.
Future<void> reloadAll(WidgetRef ref) async {
  refreshAllData(ref);
  await ref.read(jobsProvider.future);
}
