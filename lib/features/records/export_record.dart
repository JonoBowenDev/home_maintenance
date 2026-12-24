import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../services/download.dart';
import '../../services/maintenance_record.dart';
import '../common/errors.dart';

/// Builds the maintenance record PDF and downloads it. Asks first whether to
/// include photos, since they make the file much bigger and slower.
Future<void> exportMaintenanceRecord(
  BuildContext context,
  WidgetRef ref,
) async {
  final includePhotos = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Export maintenance record'),
      content: const Text(
        'A PDF of everything done, by category, with dates, who did it, '
        'costs and notes, plus your appliances. Include photos? They make '
        'the file bigger and take longer.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Without photos'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('With photos'),
        ),
      ],
    ),
  );
  if (includePhotos == null || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(
    const SnackBar(
      content: Text('Making the PDF…'),
      duration: Duration(minutes: 2),
    ),
  );
  try {
    final today = ref.read(todayProvider);
    final data = RecordData(
      today: today,
      categories: await ref.read(categoriesProvider.future),
      jobs: await ref.read(jobsProvider.future),
      completions: await ref.read(completionsProvider.future),
      attachments: await ref.read(attachmentsProvider.future),
      assets: await ref.read(assetsProvider.future),
      contacts: await ref.read(contactsProvider.future),
    );
    final attachmentRepository = ref.read(attachmentRepositoryProvider);
    final bytes = await buildMaintenanceRecord(
      data,
      loadFile: attachmentRepository.download,
      includePhotos: includePhotos,
    );
    await saveFile(
      bytes,
      'home-maintenance-record-${today.toIso()}.pdf',
      'application/pdf',
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Saved to your downloads.')));
  } catch (error) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(friendlyError(error))));
  }
}
