import 'local_date.dart';

/// A free-form group of jobs, usually a place ("Bathroom", "Exterior").
final class Category {
  const Category({required this.id, required this.name, this.iconKey});

  final String id;
  final String name;

  /// The icon picked for it, as a key from the app's icon list. Null means
  /// the icon is guessed from the name.
  final String? iconKey;
}

enum RepeatUnit {
  day('day', 'days'),
  week('week', 'weeks'),
  month('month', 'months'),
  year('year', 'years');

  const RepeatUnit(this.singular, this.plural);

  final String singular;
  final String plural;
}

/// How often a repeating job comes round, such as "every 2 weeks".
final class RepeatInterval {
  const RepeatInterval(this.every, this.unit)
    : assert(every > 0, 'A job must repeat at least every 1 unit');

  final int every;
  final RepeatUnit unit;

  @override
  bool operator ==(Object other) =>
      other is RepeatInterval && other.every == every && other.unit == unit;

  @override
  int get hashCode => Object.hash(every, unit);

  @override
  String toString() =>
      every == 1 ? 'Every ${unit.singular}' : 'Every $every ${unit.plural}';
}

/// How soon a job matters. Urgent jobs go to the top of the lists.
enum Priority {
  urgent('Urgent'),
  soon('Soon'),
  normal('Normal');

  const Priority(this.label);

  final String label;
}

/// What sort of work a job is. Separate from its category (a place), so
/// projects can be found across every place.
enum WorkType {
  maintenance('Maintenance', 'Maintenance'),
  repair('Repair', 'Repairs'),
  project('Project', 'Projects');

  const WorkType(this.label, this.plural);

  final String label;
  final String plural;
}

/// When a job is due. A job is exactly one of these kinds.
sealed class Schedule {
  const Schedule();

  /// The date the job is next due, or null for a job with no date.
  LocalDate? get dueDate;

  /// The same schedule moved to [due], such as when a job is pushed back.
  /// A job with no date stays without one.
  Schedule withDueDate(LocalDate due);
}

/// Repeats: next due one interval after the day it was last done.
final class RepeatingSchedule extends Schedule {
  const RepeatingSchedule({required this.interval, required this.nextDue});

  final RepeatInterval interval;
  final LocalDate nextDue;

  @override
  LocalDate get dueDate => nextDue;

  @override
  Schedule withDueDate(LocalDate due) =>
      RepeatingSchedule(interval: interval, nextDue: due);
}

/// Repeats in set months of the year, such as gutters every April and
/// October. Due from the 1st of the month; overdue once the month is over.
final class SeasonalSchedule extends Schedule {
  SeasonalSchedule({required List<int> months, required this.nextDue})
    : assert(months.isNotEmpty, 'A seasonal job needs at least one month'),
      months = List.unmodifiable(months.toSet().toList()..sort());

  /// 1 (January) to 12 (December), sorted, no repeats.
  final List<int> months;
  final LocalDate nextDue;

  @override
  LocalDate get dueDate => nextDue;

  @override
  Schedule withDueDate(LocalDate due) =>
      SeasonalSchedule(months: months, nextDue: due);
}

/// Done once, by a date set by hand.
final class DatedSchedule extends Schedule {
  const DatedSchedule(this.due);

  final LocalDate due;

  @override
  LocalDate get dueDate => due;

  @override
  Schedule withDueDate(LocalDate due) => DatedSchedule(due);
}

/// Done once, whenever. Never sends a reminder of its own.
final class SomedaySchedule extends Schedule {
  const SomedaySchedule();

  @override
  LocalDate? get dueDate => null;

  @override
  Schedule withDueDate(LocalDate due) => this;
}

/// The fields a person fills in when adding or editing a job.
final class JobDraft {
  const JobDraft({
    required this.name,
    required this.categoryId,
    required this.schedule,
    this.notes = '',
    this.priority = Priority.normal,
    this.workType = WorkType.maintenance,
    this.assetId,
  });

  final String name;
  final String categoryId;
  final Schedule schedule;
  final String notes;
  final Priority priority;
  final WorkType workType;

  /// The appliance the job is for, if any.
  final String? assetId;

  JobDraft copyWith({
    String? name,
    String? categoryId,
    Schedule? schedule,
    String? notes,
    Priority? priority,
    WorkType? workType,
    String? Function()? assetId,
  }) => JobDraft(
    name: name ?? this.name,
    categoryId: categoryId ?? this.categoryId,
    schedule: schedule ?? this.schedule,
    notes: notes ?? this.notes,
    priority: priority ?? this.priority,
    workType: workType ?? this.workType,
    assetId: assetId == null ? this.assetId : assetId(),
  );
}

final class Job {
  const Job({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.schedule,
    this.notes = '',
    this.priority = Priority.normal,
    this.workType = WorkType.maintenance,
    this.assetId,
    this.finishedOn,
    this.archivedAt,
  });

  final String id;
  final String name;
  final String categoryId;
  final Schedule schedule;
  final String notes;
  final Priority priority;
  final WorkType workType;
  final String? assetId;

  /// Set when a one-off job is done. It then leaves the to-do lists.
  final LocalDate? finishedOn;

  /// Set when the job is archived. Archived jobs keep their history.
  final DateTime? archivedAt;

  bool get isArchived => archivedAt != null;
  bool get isFinished => finishedOn != null;

  /// Still on the to-do lists: not archived and not a finished one-off.
  bool get isActive => !isArchived && !isFinished;

  LocalDate? get dueDate => schedule.dueDate;

  JobDraft toDraft() => JobDraft(
    name: name,
    categoryId: categoryId,
    schedule: schedule,
    notes: notes,
    priority: priority,
    workType: workType,
    assetId: assetId,
  );

  /// This job with [draft]'s fields, keeping its id and status.
  Job applying(JobDraft draft) => Job(
    id: id,
    name: draft.name.trim(),
    categoryId: draft.categoryId,
    schedule: draft.schedule,
    notes: draft.notes,
    priority: draft.priority,
    workType: draft.workType,
    assetId: draft.assetId,
    finishedOn: finishedOn,
    archivedAt: archivedAt,
  );
}

/// One time a job was done. Kept for good.
final class Completion {
  const Completion({
    required this.id,
    required this.jobId,
    required this.doneOn,
    required this.createdAt,
    this.notes = '',
    this.contactId,
    this.cost,
  });

  final String id;
  final String jobId;
  final LocalDate doneOn;
  final DateTime createdAt;
  final String notes;

  /// The tradesperson who did it, if any.
  final String? contactId;

  /// What it cost, in dollars, if recorded.
  final double? cost;
}

/// The extra details recorded when marking a job done.
final class CompletionDetails {
  const CompletionDetails({this.notes = '', this.contactId, this.cost});

  final String notes;
  final String? contactId;
  final double? cost;
}

/// An appliance or fixture worth keeping details of: hot water system, air
/// conditioner, dishwasher. Jobs can be linked to it.
final class Asset {
  const Asset({
    required this.id,
    required this.name,
    this.categoryId,
    this.make = '',
    this.model = '',
    this.serialNumber = '',
    this.purchasedOn,
    this.warrantyUntil,
    this.notes = '',
    this.archivedAt,
  });

  final String id;
  final String name;
  final String? categoryId;
  final String make;
  final String model;
  final String serialNumber;
  final LocalDate? purchasedOn;
  final LocalDate? warrantyUntil;
  final String notes;
  final DateTime? archivedAt;

  bool get isArchived => archivedAt != null;

  AssetDraft toDraft() => AssetDraft(
    name: name,
    categoryId: categoryId,
    make: make,
    model: model,
    serialNumber: serialNumber,
    purchasedOn: purchasedOn,
    warrantyUntil: warrantyUntil,
    notes: notes,
  );
}

final class AssetDraft {
  const AssetDraft({
    required this.name,
    this.categoryId,
    this.make = '',
    this.model = '',
    this.serialNumber = '',
    this.purchasedOn,
    this.warrantyUntil,
    this.notes = '',
  });

  final String name;
  final String? categoryId;
  final String make;
  final String model;
  final String serialNumber;
  final LocalDate? purchasedOn;
  final LocalDate? warrantyUntil;
  final String notes;
}

/// A tradesperson or business who works on the home.
final class Contact {
  const Contact({
    required this.id,
    required this.name,
    this.trade = '',
    this.phone = '',
    this.email = '',
    this.notes = '',
    this.archivedAt,
  });

  final String id;
  final String name;

  /// What they do, such as "Plumber".
  final String trade;
  final String phone;
  final String email;
  final String notes;
  final DateTime? archivedAt;

  bool get isArchived => archivedAt != null;

  ContactDraft toDraft() => ContactDraft(
    name: name,
    trade: trade,
    phone: phone,
    email: email,
    notes: notes,
  );
}

final class ContactDraft {
  const ContactDraft({
    required this.name,
    this.trade = '',
    this.phone = '',
    this.email = '',
    this.notes = '',
  });

  final String name;
  final String trade;
  final String phone;
  final String email;
  final String notes;
}

/// Settings kept on the server, because the reminder function reads them.
final class UserSettings {
  const UserSettings({required this.weeklyEmail, required this.calendarToken});

  final bool weeklyEmail;

  /// The secret part of the private calendar feed link. Null means the feed
  /// is off.
  final String? calendarToken;
}

/// A photo or file stored with a job, one completion of it, or an
/// appliance.
final class Attachment {
  const Attachment({
    required this.id,
    required this.storagePath,
    required this.fileName,
    required this.createdAt,
    this.jobId,
    this.assetId,
    this.completionId,
    this.contentType,
    this.sizeBytes,
  });

  final String id;

  /// Set for a job's photos and files; null for an appliance's.
  final String? jobId;

  /// Set for an appliance's manuals and receipts.
  final String? assetId;

  /// Null for a photo or file added while the job was still to do.
  final String? completionId;
  final String storagePath;
  final String fileName;
  final String? contentType;
  final int? sizeBytes;
  final DateTime createdAt;

  bool get isImage {
    final type = contentType;
    if (type != null) return type.startsWith('image/');
    final lower = fileName.toLowerCase();
    return const [
      '.jpg',
      '.jpeg',
      '.png',
      '.gif',
      '.webp',
      '.heic',
    ].any(lower.endsWith);
  }
}
