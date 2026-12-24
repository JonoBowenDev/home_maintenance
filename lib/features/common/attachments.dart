import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/providers.dart';
import '../../domain/models.dart';
import '../../services/file_picking.dart';
import '../../services/picked_file.dart';
import 'errors.dart';

/// Thumbnails of photos and chips for other files. Tap to open.
class AttachmentGallery extends StatelessWidget {
  const AttachmentGallery({super.key, required this.attachments});

  final List<Attachment> attachments;

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    final photos = attachments.where((a) => a.isImage).toList();
    final files = attachments.where((a) => !a.isImage).toList();
    return Column(
      crossAxisAlignment: .start,
      children: [
        if (photos.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final photo in photos) _PhotoThumbnail(photo)],
          ),
        if (photos.isNotEmpty && files.isNotEmpty) const SizedBox(height: 8),
        if (files.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final file in files) _FileChip(file)],
          ),
      ],
    );
  }
}

class _PhotoThumbnail extends ConsumerWidget {
  const _PhotoThumbnail(this.attachment);

  final Attachment attachment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(attachmentUrlProvider(attachment.storagePath));
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox.square(
        dimension: 88,
        child: switch (url) {
          AsyncData(:final value) => InkWell(
            onTap: () => _showPhoto(context, value, attachment.fileName),
            child: Image.network(
              value,
              fit: .cover,
              semanticLabel: attachment.fileName,
              errorBuilder: (_, _, _) => ColoredBox(
                color: scheme.surfaceContainerHighest,
                child: const Icon(Icons.broken_image_outlined),
              ),
            ),
          ),
          AsyncError() => ColoredBox(
            color: scheme.surfaceContainerHighest,
            child: const Icon(Icons.broken_image_outlined),
          ),
          _ => ColoredBox(color: scheme.surfaceContainerHighest),
        },
      ),
    );
  }

  void _showPhoto(BuildContext context, String url, String name) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                child: Image.network(url, fit: .contain, semanticLabel: name),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: SafeArea(
                child: IconButton.filledTonal(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FileChip extends ConsumerWidget {
  const _FileChip(this.attachment);

  final Attachment attachment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ActionChip(
      avatar: const Icon(Icons.attach_file, size: 18),
      label: Text(attachment.fileName, overflow: .ellipsis),
      onPressed: () async {
        try {
          final url = await ref
              .read(attachmentRepositoryProvider)
              .viewUrl(attachment.storagePath);
          await launchUrl(Uri.parse(url), webOnlyWindowName: '_blank');
        } catch (error) {
          if (context.mounted) showErrorSnackBar(context, error);
        }
      },
    );
  }
}

/// "Add photos" and "Add file" buttons that upload straight away.
class AddAttachmentButtons extends ConsumerStatefulWidget {
  const AddAttachmentButtons({
    super.key,
    this.jobId,
    this.completionId,
    this.assetId,
    this.compact = false,
  }) : assert((jobId == null) != (assetId == null));

  /// The job to attach to; or give [assetId] for an appliance instead.
  final String? jobId;
  final String? assetId;

  /// Shows one small menu button instead of two full buttons.
  final bool compact;

  /// Set to attach to one completion (the result, the receipt) rather than
  /// to the job while it's still to do (the broken part, a quote).
  final String? completionId;

  @override
  ConsumerState<AddAttachmentButtons> createState() =>
      _AddAttachmentButtonsState();
}

class _AddAttachmentButtonsState extends ConsumerState<AddAttachmentButtons> {
  bool _uploading = false;

  Future<void> _upload(Future<List<PickedFile>> Function() pick) async {
    try {
      final files = await pick();
      if (files.isEmpty) return;
      setState(() => _uploading = true);
      await uploadAll(
        ref,
        jobId: widget.jobId,
        completionId: widget.completionId,
        assetId: widget.assetId,
        files: files,
      );
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<List<PickedFile>> _pickOneFile() async {
    final file = await pickAnyFile();
    return [?file];
  }

  @override
  Widget build(BuildContext context) {
    if (_uploading && widget.compact) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (widget.compact) {
      return PopupMenuButton<bool>(
        tooltip: 'Add photos or a file',
        icon: const Icon(Icons.add_photo_alternate_outlined),
        onSelected: (photos) => _upload(photos ? pickPhotos : _pickOneFile),
        itemBuilder: (context) => const [
          PopupMenuItem(value: true, child: Text('Add photos')),
          PopupMenuItem(value: false, child: Text('Add file')),
        ],
      );
    }
    if (_uploading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text('Uploading…'),
          ],
        ),
      );
    }
    return Wrap(
      spacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: () => _upload(pickPhotos),
          icon: const Icon(Icons.add_a_photo_outlined),
          label: const Text('Add photos'),
        ),
        OutlinedButton.icon(
          onPressed: () => _upload(_pickOneFile),
          icon: const Icon(Icons.attach_file),
          label: const Text('Add file'),
        ),
      ],
    );
  }
}

/// Uploads [files] one at a time, then refreshes the attachment list.
Future<void> uploadAll(
  WidgetRef ref, {
  String? jobId,
  String? completionId,
  String? assetId,
  required List<PickedFile> files,
}) async {
  final repository = ref.read(attachmentRepositoryProvider);
  try {
    for (final file in files) {
      await repository.upload(
        jobId: jobId,
        completionId: completionId,
        assetId: assetId,
        file: file,
      );
    }
  } finally {
    ref.invalidate(attachmentsProvider);
  }
}
