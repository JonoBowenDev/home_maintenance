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

T _enumByName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return fallback;
}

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
    'seasonal' => SeasonalSchedule(
      months: [
        for (final m in (row['season_months'] as List<dynamic>))
          (m as num).toInt(),
      ],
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
    priority: _enumByName(Priority.values, row['priority'], Priority.normal),
    workType: _enumByName(
      WorkType.values,
      row['work_type'],
      WorkType.maintenance,
    ),
    assetId: row['asset_id'] as String?,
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
    'priority': draft.priority.name,
    'work_type': draft.workType.name,
    'asset_id': draft.assetId,
    'kind': switch (schedule) {
      RepeatingSchedule() => 'repeating',
      SeasonalSchedule() => 'seasonal',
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
    'season_months': switch (schedule) {
      SeasonalSchedule(:final months) => months,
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
  contactId: row['contact_id'] as String?,
  cost: (row['cost'] as num?)?.toDouble(),
);

Attachment attachmentFromRow(Row row) => Attachment(
  id: row['id'] as String,
  jobId: row['job_id'] as String?,
  assetId: row['asset_id'] as String?,
  completionId: row['completion_id'] as String?,
  storagePath: row['storage_path'] as String,
  fileName: row['file_name'] as String,
  contentType: row['content_type'] as String?,
  sizeBytes: (row['size_bytes'] as num?)?.toInt(),
  createdAt: _timestamp(row['created_at'])!,
);

Asset assetFromRow(Row row) => Asset(
  id: row['id'] as String,
  name: row['name'] as String,
  categoryId: row['category_id'] as String?,
  make: (row['make'] as String?) ?? '',
  model: (row['model'] as String?) ?? '',
  serialNumber: (row['serial_number'] as String?) ?? '',
  purchasedOn: _date(row['purchased_on']),
  warrantyUntil: _date(row['warranty_until']),
  notes: (row['notes'] as String?) ?? '',
  archivedAt: _timestamp(row['archived_at']),
);

Row assetDraftToRow(AssetDraft draft) => {
  'name': draft.name.trim(),
  'category_id': draft.categoryId,
  'make': draft.make.trim(),
  'model': draft.model.trim(),
  'serial_number': draft.serialNumber.trim(),
  'purchased_on': draft.purchasedOn?.toIso(),
  'warranty_until': draft.warrantyUntil?.toIso(),
  'notes': draft.notes.trim(),
};

Contact contactFromRow(Row row) => Contact(
  id: row['id'] as String,
  name: row['name'] as String,
  trade: (row['trade'] as String?) ?? '',
  phone: (row['phone'] as String?) ?? '',
  email: (row['email'] as String?) ?? '',
  notes: (row['notes'] as String?) ?? '',
  archivedAt: _timestamp(row['archived_at']),
);

Row contactDraftToRow(ContactDraft draft) => {
  'name': draft.name.trim(),
  'trade': draft.trade.trim(),
  'phone': draft.phone.trim(),
  'email': draft.email.trim(),
  'notes': draft.notes.trim(),
};
