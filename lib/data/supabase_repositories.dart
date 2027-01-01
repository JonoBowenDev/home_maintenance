import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../domain/due_rules.dart';
import '../domain/local_date.dart';
import '../domain/models.dart';
import '../services/picked_file.dart';
import 'repositories.dart';
import 'row_mapping.dart';

/// The private storage bucket created by the database setup script.
const attachmentsBucket = 'attachments';

const _uuid = Uuid();

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  @override
  bool get isSignedIn => _client.auth.currentSession != null;

  @override
  String? get email => _client.auth.currentUser?.email;

  @override
  Stream<bool> get signedInChanges =>
      _client.auth.onAuthStateChange.map((state) => state.session != null);

  @override
  Future<void> signIn({required String email, required String password}) =>
      _client.auth.signInWithPassword(email: email.trim(), password: password);

  @override
  Future<void> signOut({bool everywhere = false}) async {
    // The other devices go first: if that fails, this one is still signed in
    // and can try again.
    if (everywhere) await _client.auth.signOut(scope: SignOutScope.others);
    await _client.auth.signOut();
  }
}

class SupabaseCategoryRepository implements CategoryRepository {
  SupabaseCategoryRepository(this._client);

  final SupabaseClient _client;

  static const _columns = 'id, name, icon';

  @override
  Future<List<Category>> fetchAll() async {
    final rows = await _client.from('categories').select(_columns);
    return rows.map(categoryFromRow).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  @override
  Future<Category> create(String name, {String? iconKey}) async {
    final row = await _client
        .from('categories')
        .insert({'name': name.trim(), 'icon': ?iconKey})
        .select(_columns)
        .single();
    return categoryFromRow(row);
  }

  @override
  Future<void> setIcon(String id, String? iconKey) =>
      _client.from('categories').update({'icon': iconKey}).eq('id', id);

  @override
  Future<void> rename(String id, String name) =>
      _client.from('categories').update({'name': name.trim()}).eq('id', id);

  @override
  Future<void> delete(String id) =>
      _client.from('categories').delete().eq('id', id);
}

class SupabaseJobRepository implements JobRepository {
  SupabaseJobRepository(this._client);

  final SupabaseClient _client;

  static const _jobColumns =
      'id, name, category_id, notes, kind, repeat_every, repeat_unit, '
      'season_months, due_date, finished_on, archived_at, priority, '
      'work_type, asset_id';

  @override
  Future<List<Job>> fetchAll() async {
    final rows = await _client.from('jobs').select(_jobColumns);
    return rows.map(jobFromRow).toList();
  }

  @override
  Future<Job> create(JobDraft draft) async {
    final row = await _client
        .from('jobs')
        .insert(jobDraftToRow(draft))
        .select(_jobColumns)
        .single();
    return jobFromRow(row);
  }

  @override
  Future<void> update(Job original, JobDraft draft) {
    final row = jobDraftToRow(draft);
    if (draft.schedule.dueDate != original.dueDate) {
      row['last_reminded_for'] = null;
    }
    return _client.from('jobs').update(row).eq('id', original.id);
  }

  @override
  Future<void> setArchived(String id, {required bool archived}) => _client
      .from('jobs')
      .update({
        'archived_at': archived
            ? DateTime.now().toUtc().toIso8601String()
            : null,
      })
      .eq('id', id);

  @override
  Future<String> complete(
    Job job, {
    required LocalDate doneOn,
    CompletionDetails details = const CompletionDetails(),
  }) async {
    final outcome = planCompletion(job, doneOn);
    final result = await _client.rpc<dynamic>(
      'complete_job',
      params: {
        'p_job_id': job.id,
        'p_done_on': doneOn.toIso(),
        'p_notes': details.notes.trim(),
        'p_next_due': switch (outcome) {
          RescheduleOutcome(:final nextDue) => nextDue.toIso(),
          FinishOutcome() => null,
        },
        'p_contact_id': details.contactId,
        'p_cost': details.cost,
      },
    );
    return result as String;
  }

  @override
  Future<List<Completion>> fetchCompletions() async {
    final rows = await _client
        .from('completions')
        .select('id, job_id, done_on, notes, created_at, contact_id, cost')
        .order('done_on', ascending: false)
        .order('created_at', ascending: false);
    return rows.map(completionFromRow).toList();
  }
}

class SupabaseAttachmentRepository implements AttachmentRepository {
  SupabaseAttachmentRepository(this._client);

  final SupabaseClient _client;

  static const _columns =
      'id, job_id, asset_id, completion_id, storage_path, file_name, '
      'content_type, size_bytes, created_at';

  @override
  Future<List<Attachment>> fetchAll() async {
    final rows = await _client
        .from('attachments')
        .select(_columns)
        .order('created_at');
    return rows.map(attachmentFromRow).toList();
  }

  @override
  Future<Attachment> upload({
    String? jobId,
    String? completionId,
    String? assetId,
    required PickedFile file,
  }) async {
    assert((jobId == null) != (assetId == null), 'Give a job or an appliance');
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('Not signed in');

    final contentType = file.contentType ?? contentTypeFromName(file.name);
    // Files are kept under the owner's folder, which the storage rules check.
    final folder = jobId ?? 'assets/$assetId';
    final path = '$userId/$folder/${_uuid.v4()}-${_safeFileName(file.name)}';

    await _client.storage
        .from(attachmentsBucket)
        .uploadBinary(
          path,
          file.bytes,
          fileOptions: FileOptions(contentType: contentType),
        );

    final row = await _client
        .from('attachments')
        .insert({
          'job_id': jobId,
          'asset_id': assetId,
          'completion_id': completionId,
          'storage_path': path,
          'file_name': file.name,
          'content_type': contentType,
          'size_bytes': file.bytes.length,
        })
        .select(_columns)
        .single();
    return attachmentFromRow(row);
  }

  @override
  Future<String> viewUrl(String storagePath) => _client.storage
      .from(attachmentsBucket)
      .createSignedUrl(storagePath, _linkSeconds);

  @override
  Future<Uint8List> download(String storagePath) =>
      _client.storage.from(attachmentsBucket).download(storagePath);

  /// Anyone holding a file's link can open it until it expires, and links
  /// stay in the browser's history, so they're kept short.
  static const _linkSeconds = 10 * 60;

  /// Storage paths only allow some characters, so keep names simple.
  static String _safeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_');
    final trimmed = cleaned.length > 80
        ? cleaned.substring(cleaned.length - 80)
        : cleaned;
    return trimmed.isEmpty ? 'file' : trimmed;
  }
}

class SupabaseAssetRepository implements AssetRepository {
  SupabaseAssetRepository(this._client);

  final SupabaseClient _client;

  static const _columns =
      'id, name, category_id, make, model, serial_number, purchased_on, '
      'warranty_until, notes, archived_at';

  @override
  Future<List<Asset>> fetchAll() async {
    final rows = await _client.from('assets').select(_columns).order('name');
    return rows.map(assetFromRow).toList();
  }

  @override
  Future<Asset> create(AssetDraft draft) async {
    final row = await _client
        .from('assets')
        .insert(assetDraftToRow(draft))
        .select(_columns)
        .single();
    return assetFromRow(row);
  }

  @override
  Future<void> update(String id, AssetDraft draft) {
    final row = assetDraftToRow(draft);
    // A new warranty date gets a fresh warning email.
    row['warranty_reminded_for'] = null;
    return _client.from('assets').update(row).eq('id', id);
  }

  @override
  Future<void> setArchived(String id, {required bool archived}) => _client
      .from('assets')
      .update({
        'archived_at': archived
            ? DateTime.now().toUtc().toIso8601String()
            : null,
      })
      .eq('id', id);
}

class SupabaseContactRepository implements ContactRepository {
  SupabaseContactRepository(this._client);

  final SupabaseClient _client;

  static const _columns = 'id, name, trade, phone, email, notes, archived_at';

  @override
  Future<List<Contact>> fetchAll() async {
    final rows = await _client.from('contacts').select(_columns).order('name');
    return rows.map(contactFromRow).toList();
  }

  @override
  Future<Contact> create(ContactDraft draft) async {
    final row = await _client
        .from('contacts')
        .insert(contactDraftToRow(draft))
        .select(_columns)
        .single();
    return contactFromRow(row);
  }

  @override
  Future<void> update(String id, ContactDraft draft) =>
      _client.from('contacts').update(contactDraftToRow(draft)).eq('id', id);

  @override
  Future<void> setArchived(String id, {required bool archived}) => _client
      .from('contacts')
      .update({
        'archived_at': archived
            ? DateTime.now().toUtc().toIso8601String()
            : null,
      })
      .eq('id', id);
}

class SupabaseUserSettingsRepository implements UserSettingsRepository {
  SupabaseUserSettingsRepository(this._client, {required this.supabaseUrl});

  final SupabaseClient _client;
  final String supabaseUrl;

  static const _columns = 'weekly_email, calendar_token';

  static UserSettings _fromRow(Map<String, dynamic> row) => UserSettings(
    weeklyEmail: row['weekly_email'] as bool,
    calendarToken: row['calendar_token'] as String?,
  );

  @override
  Future<UserSettings> fetch() async {
    final row = await _client
        .from('user_settings')
        .select(_columns)
        .maybeSingle();
    if (row != null) return _fromRow(row);
    final created = await _client
        .from('user_settings')
        .insert(<String, dynamic>{})
        .select(_columns)
        .single();
    return _fromRow(created);
  }

  @override
  Future<void> setWeeklyEmail(bool on) async {
    await fetch(); // Makes sure the row exists.
    final userId = _client.auth.currentUser!.id;
    await _client
        .from('user_settings')
        .update({'weekly_email': on})
        .eq('owner_id', userId);
  }

  @override
  Future<void> resetCalendarToken() => _setCalendarToken(_uuid.v4());

  @override
  Future<void> turnOffCalendarFeed() => _setCalendarToken(null);

  Future<void> _setCalendarToken(String? token) async {
    await fetch();
    final userId = _client.auth.currentUser!.id;
    await _client
        .from('user_settings')
        .update({'calendar_token': token})
        .eq('owner_id', userId);
  }

  @override
  String calendarFeedUrl(String token) =>
      '$supabaseUrl/functions/v1/calendar-feed?token=$token';
}
