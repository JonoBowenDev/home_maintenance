import '../domain/local_date.dart';
import '../domain/models.dart';

/// Converts between database rows and the app's models.
typedef Row = Map<String, dynamic>;

Category categoryFromRow(Row row) => Category(
  id: row['id'] as String,
  name: row['name'] as String,
  iconKey: row['icon'] as String?,
);

LocalDate? _date(Object? value) =>
    value == null ? null : LocalDate.parse(value as String);

DateTime? _timestamp(Object? value) =>
    value == null ? null : DateTime.parse(value as String);

Job jobFromRow(Row row) {
  final kind = row['kind'] as String;
  final Schedule schedule = switch (kind) {
    'repeating' => RepeatingSchedule(
      interval: RepeatInterval(
        row['repeat_every'] as int,
        RepeatUnit.values.byName(row['repeat_unit'] as String),
      ),
      nextDue: _date(row['due_date'])!,
    ),
    'dated' => DatedSchedule(_date(row['due_date'])!),
    'someday' => const SomedaySchedule(),
    _ => throw FormatException('Unknown job kind', kind),
  };
  return Job(
    id: row['id'] as String,
    name: row['name'] as String,
    categoryId: row['category_id'] as String,
    schedule: schedule,
    notes: (row['notes'] as String?) ?? '',
    finishedOn: _date(row['finished_on']),
    archivedAt: _timestamp(row['archived_at']),
  );
}

/// The columns written when a job is added or edited.
Row jobDraftToRow(JobDraft draft) {
  final schedule = draft.schedule;
  return {
    'name': draft.name.trim(),
    'category_id': draft.categoryId,
    'notes': draft.notes.trim(),
    'kind': switch (schedule) {
      RepeatingSchedule() => 'repeating',
      DatedSchedule() => 'dated',
      SomedaySchedule() => 'someday',
    },
    'repeat_every': switch (schedule) {
      RepeatingSchedule(:final interval) => interval.every,
      _ => null,
    },
    'repeat_unit': switch (schedule) {
      RepeatingSchedule(:final interval) => interval.unit.name,
      _ => null,
    },
    'due_date': schedule.dueDate?.toIso(),
  };
}

Completion completionFromRow(Row row) => Completion(
  id: row['id'] as String,
  jobId: row['job_id'] as String,
  doneOn: _date(row['done_on'])!,
  createdAt: _timestamp(row['created_at'])!,
  notes: (row['notes'] as String?) ?? '',
);

Attachment attachmentFromRow(Row row) => Attachment(
  id: row['id'] as String,
  jobId: row['job_id'] as String,
  completionId: row['completion_id'] as String?,
  storagePath: row['storage_path'] as String,
  fileName: row['file_name'] as String,
  contentType: row['content_type'] as String?,
  sizeBytes: (row['size_bytes'] as num?)?.toInt(),
  createdAt: _timestamp(row['created_at'])!,
);
