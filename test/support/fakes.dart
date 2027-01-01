import 'dart:async';
import 'dart:typed_data';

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
  final assets = <Asset>[];
  final contacts = <Contact>[];
  final fileBytes = <String, Uint8List>{};
  var settings = const UserSettings(weeklyEmail: false, calendarToken: null);
  var _nextId = 1;

  String newId() => 'id-${_nextId++}';

  late final auth = FakeAuthRepository();
  late final categoryRepository = _FakeCategoryRepository(this);
  late final jobRepository = _FakeJobRepository(this);
  late final attachmentRepository = _FakeAttachmentRepository(this);
  late final assetRepository = _FakeAssetRepository(this);
  late final contactRepository = _FakeContactRepository(this);
  late final userSettingsRepository = _FakeUserSettingsRepository(this);

  List<Override> overrides({
    required LocalDate today,
    required SharedPreferences preferences,
  }) => [
    sharedPreferencesProvider.overrideWithValue(preferences),
    authRepositoryProvider.overrideWithValue(auth),
    categoryRepositoryProvider.overrideWithValue(categoryRepository),
    jobRepositoryProvider.overrideWithValue(jobRepository),
    attachmentRepositoryProvider.overrideWithValue(attachmentRepository),
    assetRepositoryProvider.overrideWithValue(assetRepository),
    contactRepositoryProvider.overrideWithValue(contactRepository),
    userSettingsRepositoryProvider.overrideWithValue(userSettingsRepository),
    todayProvider.overrideWithValue(today),
  ];
}

class FakeAuthRepository implements AuthRepository {
  bool signedIn = true;
  bool signedOutEverywhere = false;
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
  Future<void> signOut({bool everywhere = false}) async {
    signedOutEverywhere = everywhere;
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
  Future<Category> create(String name, {String? iconKey}) async {
    if (_db.categories.any(
      (c) => c.name.toLowerCase() == name.trim().toLowerCase(),
    )) {
      throw StateError('That name is already in use.');
    }
    final category = Category(
      id: _db.newId(),
      name: name.trim(),
      iconKey: iconKey,
    );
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
      priority: draft.priority,
      workType: draft.workType,
      assetId: draft.assetId,
    );
    _db.jobs.add(job);
    return job;
  }

  @override
  Future<void> update(Job original, JobDraft draft) async {
    _replace(original.id, (job) => job.applying(draft));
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
        priority: job.priority,
        workType: job.workType,
        assetId: job.assetId,
        finishedOn: job.finishedOn,
        archivedAt: archived ? DateTime(2026) : null,
      ),
    );
  }

  @override
  Future<String> complete(
    Job job, {
    required LocalDate doneOn,
    CompletionDetails details = const CompletionDetails(),
  }) async {
    final current = _db.jobs.singleWhere((j) => j.id == job.id);
    if (!current.isActive) {
      throw StateError('Job not found, archived or already finished');
    }
    final completion = Completion(
      id: _db.newId(),
      jobId: job.id,
      doneOn: doneOn,
      createdAt: DateTime.now(),
      notes: details.notes.trim(),
      contactId: details.contactId,
      cost: details.cost,
    );
    _db.completions.insert(0, completion);
    final outcome = planCompletion(current, doneOn);
    _replace(
      job.id,
      (current) => Job(
        id: current.id,
        name: current.name,
        categoryId: current.categoryId,
        notes: current.notes,
        priority: current.priority,
        workType: current.workType,
        assetId: current.assetId,
        archivedAt: current.archivedAt,
        schedule: switch (outcome) {
          RescheduleOutcome(:final nextDue) => current.schedule.withDueDate(
            nextDue,
          ),
          FinishOutcome() => current.schedule,
        },
        finishedOn: switch (outcome) {
          FinishOutcome(:final finishedOn) => finishedOn,
          RescheduleOutcome() => null,
        },
      ),
    );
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
    String? jobId,
    String? completionId,
    String? assetId,
    required PickedFile file,
  }) async {
    if ((jobId == null) == (assetId == null)) {
      throw StateError('Give a job or an appliance');
    }
    final path = 'me/${jobId ?? 'assets/$assetId'}/${_db.newId()}-${file.name}';
    final attachment = Attachment(
      id: _db.newId(),
      jobId: jobId,
      assetId: assetId,
      completionId: completionId,
      storagePath: path,
      fileName: file.name,
      contentType: file.contentType,
      sizeBytes: file.bytes.length,
      createdAt: DateTime.now(),
    );
    _db.attachments.add(attachment);
    _db.fileBytes[path] = file.bytes;
    return attachment;
  }

  @override
  Future<String> viewUrl(String storagePath) async =>
      'https://example.com/$storagePath';

  @override
  Future<Uint8List> download(String storagePath) async =>
      _db.fileBytes[storagePath] ?? Uint8List(0);
}

class _FakeAssetRepository implements AssetRepository {
  _FakeAssetRepository(this._db);

  final FakeBackend _db;

  @override
  Future<List<Asset>> fetchAll() async =>
      [..._db.assets]..sort((a, b) => a.name.compareTo(b.name));

  Asset _build(String id, AssetDraft d, DateTime? archivedAt) => Asset(
    id: id,
    name: d.name.trim(),
    categoryId: d.categoryId,
    make: d.make,
    model: d.model,
    serialNumber: d.serialNumber,
    purchasedOn: d.purchasedOn,
    warrantyUntil: d.warrantyUntil,
    notes: d.notes,
    archivedAt: archivedAt,
  );

  @override
  Future<Asset> create(AssetDraft draft) async {
    final asset = _build(_db.newId(), draft, null);
    _db.assets.add(asset);
    return asset;
  }

  @override
  Future<void> update(String id, AssetDraft draft) async {
    final i = _db.assets.indexWhere((a) => a.id == id);
    _db.assets[i] = _build(id, draft, _db.assets[i].archivedAt);
  }

  @override
  Future<void> setArchived(String id, {required bool archived}) async {
    final i = _db.assets.indexWhere((a) => a.id == id);
    final old = _db.assets[i];
    _db.assets[i] = _build(id, old.toDraft(), archived ? DateTime(2026) : null);
  }
}

class _FakeContactRepository implements ContactRepository {
  _FakeContactRepository(this._db);

  final FakeBackend _db;

  @override
  Future<List<Contact>> fetchAll() async =>
      [..._db.contacts]..sort((a, b) => a.name.compareTo(b.name));

  Contact _build(String id, ContactDraft d, DateTime? archivedAt) => Contact(
    id: id,
    name: d.name.trim(),
    trade: d.trade,
    phone: d.phone,
    email: d.email,
    notes: d.notes,
    archivedAt: archivedAt,
  );

  @override
  Future<Contact> create(ContactDraft draft) async {
    final contact = _build(_db.newId(), draft, null);
    _db.contacts.add(contact);
    return contact;
  }

  @override
  Future<void> update(String id, ContactDraft draft) async {
    final i = _db.contacts.indexWhere((c) => c.id == id);
    _db.contacts[i] = _build(id, draft, _db.contacts[i].archivedAt);
  }

  @override
  Future<void> setArchived(String id, {required bool archived}) async {
    final i = _db.contacts.indexWhere((c) => c.id == id);
    final old = _db.contacts[i];
    _db.contacts[i] = _build(
      id,
      old.toDraft(),
      archived ? DateTime(2026) : null,
    );
  }
}

class _FakeUserSettingsRepository implements UserSettingsRepository {
  _FakeUserSettingsRepository(this._db);

  final FakeBackend _db;
  var _tokens = 0;

  @override
  Future<UserSettings> fetch() async => _db.settings;

  @override
  Future<void> setWeeklyEmail(bool on) async {
    _db.settings = UserSettings(
      weeklyEmail: on,
      calendarToken: _db.settings.calendarToken,
    );
  }

  @override
  Future<void> resetCalendarToken() async {
    _db.settings = UserSettings(
      weeklyEmail: _db.settings.weeklyEmail,
      calendarToken: 'tok-${++_tokens}',
    );
  }

  @override
  Future<void> turnOffCalendarFeed() async {
    _db.settings = UserSettings(
      weeklyEmail: _db.settings.weeklyEmail,
      calendarToken: null,
    );
  }

  @override
  String calendarFeedUrl(String token) =>
      'https://example.supabase.co/functions/v1/calendar-feed?token=$token';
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
