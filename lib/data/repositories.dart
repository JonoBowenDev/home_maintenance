import '../domain/local_date.dart';
import '../domain/models.dart';
import '../services/picked_file.dart';

/// Signing in and out. There is no sign-up in the app: the single user is
/// created in the Supabase dashboard (see docs/SETUP.md).
abstract interface class AuthRepository {
  bool get isSignedIn;
  String? get email;

  /// Emits whenever the person signs in or out.
  Stream<bool> get signedInChanges;

  Future<void> signIn({required String email, required String password});
  Future<void> signOut();
}

abstract interface class CategoryRepository {
  Future<List<Category>> fetchAll();
  Future<Category> create(String name);
  Future<void> rename(String id, String name);

  /// Saves the icon picked for a category. Null goes back to guessing it
  /// from the name.
  Future<void> setIcon(String id, String? iconKey);

  /// Fails if any job, archived ones included, is in the category.
  Future<void> delete(String id);
}

abstract interface class JobRepository {
  /// Every job, including finished and archived ones.
  Future<List<Job>> fetchAll();
  Future<Job> create(JobDraft draft);

  /// Saves [draft] over [original]. A changed due date gets a fresh reminder.
  Future<void> update(Job original, JobDraft draft);
  Future<void> setArchived(String id, {required bool archived});

  /// Records that [job] was done on [doneOn] and updates it, in one step.
  /// Returns the new completion's id.
  Future<String> complete(Job job, {required LocalDate doneOn, String notes});

  /// Every completion of every job.
  Future<List<Completion>> fetchCompletions();
}

abstract interface class AttachmentRepository {
  Future<List<Attachment>> fetchAll();

  Future<Attachment> upload({
    required String jobId,
    String? completionId,
    required PickedFile file,
  });

  /// A short-lived link for viewing or downloading the file.
  Future<String> viewUrl(String storagePath);
}
