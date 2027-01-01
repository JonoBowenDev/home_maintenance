import 'dart:typed_data';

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

  /// Signs out this device, or with [everywhere] every device.
  Future<void> signOut({bool everywhere = false});
}

abstract interface class CategoryRepository {
  Future<List<Category>> fetchAll();
  Future<Category> create(String name, {String? iconKey});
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
  Future<String> complete(
    Job job, {
    required LocalDate doneOn,
    CompletionDetails details = const CompletionDetails(),
  });

  /// Every completion of every job.
  Future<List<Completion>> fetchCompletions();
}

abstract interface class AttachmentRepository {
  Future<List<Attachment>> fetchAll();

  /// Stores [file] with a job (and optionally one completion of it), or
  /// with an appliance. Exactly one of [jobId] and [assetId] is given.
  Future<Attachment> upload({
    String? jobId,
    String? completionId,
    String? assetId,
    required PickedFile file,
  });

  /// A short-lived link for viewing or downloading the file.
  Future<String> viewUrl(String storagePath);

  /// The file's contents, such as for putting photos in the exported record.
  Future<Uint8List> download(String storagePath);
}

/// Appliances. Archived, never deleted, since jobs can point at them.
abstract interface class AssetRepository {
  Future<List<Asset>> fetchAll();
  Future<Asset> create(AssetDraft draft);
  Future<void> update(String id, AssetDraft draft);
  Future<void> setArchived(String id, {required bool archived});
}

/// Tradespeople. Archived, never deleted, since completions point at them.
abstract interface class ContactRepository {
  Future<List<Contact>> fetchAll();
  Future<Contact> create(ContactDraft draft);
  Future<void> update(String id, ContactDraft draft);
  Future<void> setArchived(String id, {required bool archived});
}

/// Settings the reminder function needs, kept on the server.
abstract interface class UserSettingsRepository {
  /// The signed-in person's settings, created with defaults if missing.
  Future<UserSettings> fetch();
  Future<void> setWeeklyEmail(bool on);

  /// Turns the calendar feed on with a new link. Any old link stops working.
  Future<void> resetCalendarToken();

  /// Turns the calendar feed off, so its link stops working.
  Future<void> turnOffCalendarFeed();

  /// The address of the private calendar feed for [token].
  String calendarFeedUrl(String token);
}
