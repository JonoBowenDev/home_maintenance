import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:home_maintenance/data/providers.dart';
import 'package:home_maintenance/data/repositories.dart';
import 'package:home_maintenance/data/settings.dart';
import 'package:home_maintenance/domain/due_rules.dart';
import 'package:home_maintenance/domain/local_date.dart';
import 'package:home_maintenance/domain/models.dart';
import 'package:home_maintenance/services/picked_file.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// In-memory stand-ins for the Supabase repositories, so screens can be
/// tested without a server. They follow the same rules as the database.
class FakeBackend {
  final categories = <Category>[];
  final jobs = <Job>[];
  final completions = <Completion>[];
  final attachments = <Attachment>[];
  var _nextId = 1;

  String newId() => 'id-${_nextId++}';

  late final auth = FakeAuthRepository();
  late final categoryRepository = _FakeCategoryRepository(this);
  late final jobRepository = _FakeJobRepository(this);
  late final attachmentRepository = _FakeAttachmentRepository(this);

  List<Override> overrides({
    required LocalDate today,
    required SharedPreferences preferences,
  }) => [
    sharedPreferencesProvider.overrideWithValue(preferences),
    authRepositoryProvider.overrideWithValue(auth),
    categoryRepositoryProvider.overrideWithValue(categoryRepository),
    jobRepositoryProvider.overrideWithValue(jobRepository),
    attachmentRepositoryProvider.overrideWithValue(attachmentRepository),
    todayProvider.overrideWithValue(today),
  ];
}

class FakeAuthRepository implements AuthRepository {
  bool signedIn = true;
  final _changes = StreamController<bool>.broadcast();

  @override
  bool get isSignedIn => signedIn;

  @override
  String? get email => signedIn ? 'me@example.com' : null;

  @override
  Stream<bool> get signedInChanges => _changes.stream;

  @override
  Future<void> signIn({required String email, required String password}) async {
    if (password != 'right') throw Exception('Wrong password');
    signedIn = true;
    _changes.add(true);
  }

  @override
  Future<void> signOut() async {
    signedIn = false;
    _changes.add(false);
  }
}

class _FakeCategoryRepository implements CategoryRepository {
  _FakeCategoryRepository(this._db);

  final FakeBackend _db;

  @override
  Future<List<Category>> fetchAll() async =>
      [..._db.categories]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  @override
  Future<Category> create(String name) async {
    final category = Category(id: _db.newId(), name: name.trim());
    _db.categories.add(category);
    return category;
  }

  @override
  Future<void> rename(String id, String name) async {
    final i = _db.categories.indexWhere((c) => c.id == id);
    final old = _db.categories[i];
    _db.categories[i] = Category(
      id: id,
      name: name.trim(),
      iconKey: old.iconKey,
    );
  }

  @override
  Future<void> setIcon(String id, String? iconKey) async {
    final i = _db.categories.indexWhere((c) => c.id == id);
    final old = _db.categories[i];
    _db.categories[i] = Category(id: id, name: old.name, iconKey: iconKey);
  }

  @override
  Future<void> delete(String id) async {
    if (_db.jobs.any((j) => j.categoryId == id)) {
      throw StateError('Category still has jobs');
    }
    _db.categories.removeWhere((c) => c.id == id);
  }
}

class _FakeJobRepository implements JobRepository {
  _FakeJobRepository(this._db);

  final FakeBackend _db;

  @override
  Future<List<Job>> fetchAll() async => [..._db.jobs];

  @override
  Future<Job> create(JobDraft draft) async {
    final job = Job(
      id: _db.newId(),
      name: draft.name.trim(),
      categoryId: draft.categoryId,
      schedule: draft.schedule,
      notes: draft.notes,
    );
    _db.jobs.add(job);
    return job;
  }

  @override
  Future<void> update(Job original, JobDraft draft) async {
    _replace(
      original.id,
      (job) => Job(
        id: job.id,
        name: draft.name.trim(),
        categoryId: draft.categoryId,
        schedule: draft.schedule,
        notes: draft.notes,
        finishedOn: job.finishedOn,
        archivedAt: job.archivedAt,
      ),
    );
  }

  @override
  Future<void> setArchived(String id, {required bool archived}) async {
    _replace(
      id,
      (job) => Job(
        id: job.id,
        name: job.name,
        categoryId: job.categoryId,
        schedule: job.schedule,
        notes: job.notes,
        finishedOn: job.finishedOn,
        archivedAt: archived ? DateTime(2026) : null,
      ),
    );
  }

  @override
  Future<String> complete(
    Job job, {
    required LocalDate doneOn,
    String notes = '',
  }) async {
    final completion = Completion(
      id: _db.newId(),
      jobId: job.id,
      doneOn: doneOn,
      createdAt: DateTime.now(),
      notes: notes.trim(),
    );
    _db.completions.insert(0, completion);
    _replace(job.id, (current) {
      final outcome = planCompletion(current, doneOn);
      return Job(
        id: current.id,
        name: current.name,
        categoryId: current.categoryId,
        notes: current.notes,
        archivedAt: current.archivedAt,
        schedule: switch ((outcome, current.schedule)) {
          (
            RescheduleOutcome(:final nextDue),
            RepeatingSchedule(:final interval),
          ) =>
            RepeatingSchedule(interval: interval, nextDue: nextDue),
          _ => current.schedule,
        },
        finishedOn: switch (outcome) {
          FinishOutcome(:final finishedOn) => finishedOn,
          RescheduleOutcome() => null,
        },
      );
    });
    return completion.id;
  }

  @override
  Future<List<Completion>> fetchCompletions() async =>
      [..._db.completions]..sort((a, b) => b.doneOn.compareTo(a.doneOn));

  void _replace(String id, Job Function(Job) change) {
    final i = _db.jobs.indexWhere((j) => j.id == id);
    _db.jobs[i] = change(_db.jobs[i]);
  }
}

class _FakeAttachmentRepository implements AttachmentRepository {
  _FakeAttachmentRepository(this._db);

  final FakeBackend _db;

  @override
  Future<List<Attachment>> fetchAll() async => [..._db.attachments];

  @override
  Future<Attachment> upload({
    required String jobId,
    String? completionId,
    required PickedFile file,
  }) async {
    final attachment = Attachment(
      id: _db.newId(),
      jobId: jobId,
      completionId: completionId,
      storagePath: 'me/$jobId/${file.name}',
      fileName: file.name,
      contentType: file.contentType,
      sizeBytes: file.bytes.length,
      createdAt: DateTime.now(),
    );
    _db.attachments.add(attachment);
    return attachment;
  }

  @override
  Future<String> viewUrl(String storagePath) async =>
      'https://example.com/$storagePath';
}

/// The sample jobs from docs/PRODUCT.md.
FakeBackend sampleBackend() {
  final db = FakeBackend();
  const outside = Category(id: 'outside', name: 'Outside');
  const bathroom = Category(id: 'bathroom', name: 'Bathroom');
  db.categories.addAll([outside, bathroom]);
  db.jobs.addAll([
    Job(
      id: 'mow',
      name: 'Mow lawn',
      categoryId: outside.id,
      schedule: RepeatingSchedule(
        interval: const RepeatInterval(2, RepeatUnit.week),
        nextDue: LocalDate(2026, 5, 10),
      ),
    ),
    Job(
      id: 'gutters',
      name: 'Clean gutters',
      categoryId: outside.id,
      schedule: RepeatingSchedule(
        interval: const RepeatInterval(1, RepeatUnit.year),
        nextDue: LocalDate(2026, 3, 1),
      ),
    ),
    Job(
      id: 'leak',
      name: 'Fix water tank overflow leak',
      categoryId: outside.id,
      schedule: DatedSchedule(LocalDate(2026, 5, 20)),
    ),
    Job(
      id: 'stairs',
      name: 'Rebuild stairs',
      categoryId: outside.id,
      schedule: const SomedaySchedule(),
    ),
    Job(
      id: 'handle',
      name: 'Add shower door handle',
      categoryId: bathroom.id,
      schedule: const SomedaySchedule(),
    ),
  ]);
  return db;
}
