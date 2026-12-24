import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/models.dart';
import '../../services/picked_file.dart';
import '../../services/sample_files.dart';

/// The sample job's name, so it is easy to spot and archive later.
const sampleJobName = 'Service hot water system (sample)';

/// Adds a realistic repeating job with three past completions, notes, two
/// photos, a PDF invoice and a photo on the job itself, using the signed-in
/// account. Returns the new job's id.
///
/// It goes through the normal repositories, so it obeys the same rules as
/// anything added by hand, and its history is kept for good like any other.
Future<String> addSampleJob(WidgetRef ref) async {
  final categories = ref.read(categoryRepositoryProvider);
  final jobs = ref.read(jobRepositoryProvider);
  final attachments = ref.read(attachmentRepositoryProvider);
  final today = ref.read(todayProvider);

  // Use a systems category if there is one, then an outdoor one, otherwise
  // make "Systems & appliances".
  final existing = await categories.fetchAll();
  Category? matching(String pattern) => existing
      .where((c) => RegExp(pattern, caseSensitive: false).hasMatch(c.name))
      .firstOrNull;
  final category =
      matching(r'system|appliance') ??
      matching(r'exterior|outside|outdoor') ??
      await categories.create('Systems & appliances', iconKey: 'systems');

  // A sample appliance with its warranty, and the plumber who did the work.
  final asset = await ref
      .read(assetRepositoryProvider)
      .create(
        AssetDraft(
          name: 'Hot water system (sample)',
          categoryId: category.id,
          make: 'Sample Heaters',
          model: 'EL315',
          serialNumber: 'SH-0042-7781',
          purchasedOn: today.addYears(-4),
          warrantyUntil: today.addYears(1),
          notes: '315 L electric storage tank. Tank warranty 5 years.',
        ),
      );
  final plumber = await ref
      .read(contactRepositoryProvider)
      .create(
        const ContactDraft(
          name: 'Sample Plumbing Co. (sample)',
          trade: 'Plumber',
          phone: '0400 000 000',
          notes: 'Made up for the sample job.',
        ),
      );

  const interval = RepeatInterval(1, RepeatUnit.year);
  final firstDone = today.addMonths(-30);
  final job = await jobs.create(
    JobDraft(
      name: sampleJobName,
      categoryId: category.id,
      schedule: RepeatingSchedule(interval: interval, nextDue: firstDone),
      assetId: asset.id,
      notes:
          'Electric storage tank on the side of the house. Lift the relief '
          'valve lever yearly, and have the anode checked every few years.',
    ),
  );

  Future<void> upload(PickedFile file, {String? completionId}) =>
      attachments.upload(jobId: job.id, completionId: completionId, file: file);

  // A photo kept with the job itself, not with one completion.
  await upload(
    await drawSamplePhoto(
      caption: 'Model plate: 315 L electric',
      fileName: 'model-plate.png',
      sky: const Color(0xFF90A4AE),
    ),
  );

  // Oldest first, so each completion moves the due date on a year from the
  // day it was done, exactly as tapping Done would.
  await jobs.complete(
    job,
    doneOn: firstDone,
    details: const CompletionDetails(
      notes:
          'Lifted the relief valve lever. Water ran clear and it reset fine.',
    ),
  );

  final invoiceDay = today.addMonths(-18);
  final withInvoice = await jobs.complete(
    job,
    doneOn: invoiceDay,
    details: CompletionDetails(
      notes:
          'Plumber replaced the sacrificial anode, which was badly worn. '
          'Invoice attached.',
      contactId: plumber.id,
      cost: 210,
    ),
  );
  await upload(
    PickedFile(
      bytes: buildSimplePdf(
        title: 'Tax invoice (sample)',
        lines: [
          'Sample Plumbing Co.',
          'Date: ${invoiceDay.toIso()}',
          '',
          'Replace sacrificial anode, 315 L electric HWS    \$165.00',
          'Inspect and test relief valve                  \$45.00',
          '',
          'Total (incl. GST)                              \$210.00',
          '',
          'This is a made-up invoice for the sample job.',
        ],
      ),
      name: 'invoice-anode-replacement.pdf',
      contentType: 'application/pdf',
    ),
    completionId: withInvoice,
  );

  final latest = await jobs.complete(
    job,
    doneOn: today.addMonths(-6),
    details: const CompletionDetails(
      notes:
          'Flushed the tank. Only a little sediment. Before and after photos.',
    ),
  );
  await upload(
    await drawSamplePhoto(
      caption: 'Before: draining sediment',
      fileName: 'before-flush.png',
      sky: const Color(0xFFFFCC80),
      sediment: true,
    ),
    completionId: latest,
  );
  await upload(
    await drawSamplePhoto(
      caption: 'After: flushed and refilled',
      fileName: 'after-flush.png',
      sky: const Color(0xFF81D4FA),
    ),
    completionId: latest,
  );

  refreshAllData(ref);
  return job.id;
}
