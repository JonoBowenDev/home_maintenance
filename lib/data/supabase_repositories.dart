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
  Future<void> signOut() => _client.auth.signOut();
}

class SupabaseCategoryRepository implements CategoryRepository {
  SupabaseCategoryRepository(this._client);

  final SupabaseClient _client;

  /// False once we've seen that the `icon` column doesn't exist yet, because
  /// migration 2 hasn't been run. The app then keeps working, guessing icons
  /// from names, until it is.
  bool _hasIconColumn = true;

  String get _columns => _hasIconColumn ? 'id, name, icon' : 'id, name';

  /// Runs [query], retrying without the `icon` column if it's missing.
  Future<T> _withIconFallback<T>(Future<T> Function() query) async {
    try {
      return await query();
    } on PostgrestException catch (error) {
      final missingColumn =
          _hasIconColumn &&
          (error.code == '42703' || error.message.contains('icon'));
      if (!missingColumn) rethrow;
      _hasIconColumn = false;
      return query();
    }
  }

  @override
  Future<List<Category>> fetchAll() => _withIconFallback(() async {
    final rows = await _client.from('categories').select(_columns);
    return rows.map(categoryFromRow).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  });

  @override
  Future<Category> create(String name) => _withIconFallback(() async {
    final row = await _client
        .from('categories')
        .insert({'name': name.trim()})
        .select(_columns)
        .single();
    return categoryFromRow(row);
  });

  @override
  Future<void> setIcon(String id, String? iconKey) async {
    try {
      await _client.from('categories').update({'icon': iconKey}).eq('id', id);
    } on PostgrestException catch (error) {
      if (error.code == '42703' || error.message.contains('icon')) {
        throw StateError(
          'Saving icons needs the second database update. Run '
          'supabase/migrations/20261224000000_category_icons_and_defaults.sql '
          'in the Supabase SQL Editor (see docs/SETUP.md).',
        );
      }
      rethrow;
    }
  }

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
      'due_date, finished_on, archived_at';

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
    String notes = '',
  }) async {
    final outcome = planCompletion(job, doneOn);
    final result = await _client.rpc<dynamic>(
      'complete_job',
      params: {
        'p_job_id': job.id,
        'p_done_on': doneOn.toIso(),
        'p_notes': notes.trim(),
        'p_next_due': switch (outcome) {
          RescheduleOutcome(:final nextDue) => nextDue.toIso(),
          FinishOutcome() => null,
        },
      },
    );
    return result as String;
  }

  @override
  Future<List<Completion>> fetchCompletions() async {
    final rows = await _client
        .from('completions')
        .select('id, job_id, done_on, notes, created_at')
        .order('done_on', ascending: false)
        .order('created_at', ascending: false);
    return rows.map(completionFromRow).toList();
  }
}

class SupabaseAttachmentRepository implements AttachmentRepository {
  SupabaseAttachmentRepository(this._client);

  final SupabaseClient _client;
  static const _uuid = Uuid();

  @override
  Future<List<Attachment>> fetchAll() async {
    final rows = await _client
        .from('attachments')
        .select(
          'id, job_id, completion_id, storage_path, file_name, '
          'content_type, size_bytes, created_at',
        )
        .order('created_at');
    return rows.map(attachmentFromRow).toList();
  }

  @override
  Future<Attachment> upload({
    required String jobId,
    String? completionId,
    required PickedFile file,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('Not signed in');

    final contentType = file.contentType ?? contentTypeFromName(file.name);
    // Files are kept under the owner's folder, which the storage rules check.
    final path = '$userId/$jobId/${_uuid.v4()}-${_safeFileName(file.name)}';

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
          'completion_id': completionId,
          'storage_path': path,
          'file_name': file.name,
          'content_type': contentType,
          'size_bytes': file.bytes.length,
        })
        .select(
          'id, job_id, completion_id, storage_path, file_name, '
          'content_type, size_bytes, created_at',
        )
        .single();
    return attachmentFromRow(row);
  }

  @override
  Future<String> viewUrl(String storagePath) => _client.storage
      .from(attachmentsBucket)
      .createSignedUrl(storagePath, 60 * 60);

  /// Storage paths only allow some characters, so keep names simple.
  static String _safeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_');
    final trimmed = cleaned.length > 80
        ? cleaned.substring(cleaned.length - 80)
        : cleaned;
    return trimmed.isEmpty ? 'file' : trimmed;
  }
}
