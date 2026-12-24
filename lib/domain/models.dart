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

/// When a job is due. A job is exactly one of the three kinds.
sealed class Schedule {
  const Schedule();

  /// The date the job is next due, or null for a job with no date.
  LocalDate? get dueDate;
}

/// Repeats: next due one interval after the day it was last done.
final class RepeatingSchedule extends Schedule {
  const RepeatingSchedule({required this.interval, required this.nextDue});

  final RepeatInterval interval;
  final LocalDate nextDue;

  @override
  LocalDate get dueDate => nextDue;
}

/// Done once, by a date set by hand.
final class DatedSchedule extends Schedule {
  const DatedSchedule(this.due);

  final LocalDate due;

  @override
  LocalDate get dueDate => due;
}

/// Done once, whenever. Never sends a reminder.
final class SomedaySchedule extends Schedule {
  const SomedaySchedule();

  @override
  LocalDate? get dueDate => null;
}

/// The fields a person fills in when adding or editing a job.
final class JobDraft {
  const JobDraft({
    required this.name,
    required this.categoryId,
    required this.schedule,
    this.notes = '',
  });

  final String name;
  final String categoryId;
  final Schedule schedule;
  final String notes;
}

final class Job {
  const Job({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.schedule,
    this.notes = '',
    this.finishedOn,
    this.archivedAt,
  });

  final String id;
  final String name;
  final String categoryId;
  final Schedule schedule;
  final String notes;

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
  });

  final String id;
  final String jobId;
  final LocalDate doneOn;
  final DateTime createdAt;
  final String notes;
}

/// A photo or file stored with a job, or with one completion of it.
final class Attachment {
  const Attachment({
    required this.id,
    required this.jobId,
    required this.storagePath,
    required this.fileName,
    required this.createdAt,
    this.completionId,
    this.contentType,
    this.sizeBytes,
  });

  final String id;
  final String jobId;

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
