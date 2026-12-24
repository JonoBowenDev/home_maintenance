import 'package:desktop_drop/desktop_drop.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/image_shrink.dart';
import '../../services/picked_file.dart';
import 'errors.dart';

/// Lets photos and files be dragged in from a folder on a computer.
///
/// While something is dragged over [child], it is outlined with a "Drop to
/// attach" label. Folders are ignored and photos are shrunk before
/// [onFiles] is called.
class FileDropZone extends StatefulWidget {
  const FileDropZone({
    super.key,
    required this.child,
    required this.onFiles,
    this.label = 'Drop to attach',
    this.enabled = true,
  });

  final Widget child;
  final Future<void> Function(List<PickedFile> files) onFiles;
  final String label;
  final bool enabled;

  @override
  State<FileDropZone> createState() => _FileDropZoneState();
}

class _FileDropZoneState extends State<FileDropZone> {
  bool _dragging = false;

  Future<void> _onDrop(DropDoneDetails details) async {
    setState(() => _dragging = false);
    try {
      final files = <PickedFile>[];
      for (final item in details.files) {
        if (item is DropItemDirectory) continue;
        final bytes = await item.readAsBytes();
        if (bytes.isEmpty) continue;
        files.add(
          await shrinkPhoto(
            PickedFile(
              bytes: bytes,
              name: item.name,
              contentType: (item.mimeType?.isEmpty ?? true)
                  ? contentTypeFromName(item.name)
                  : item.mimeType,
            ),
          ),
        );
      }
      if (files.isEmpty) {
        if (mounted) showMessage(context, 'Folders can\'t be attached.');
        return;
      }
      await widget.onFiles(files);
    } catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DropTarget(
      enable: widget.enabled,
      onDragEntered: (_) => setState(() => _dragging = true),
      onDragExited: (_) => setState(() => _dragging = false),
      onDragDone: _onDrop,
      child: Stack(
        children: [
          widget.child,
          if (_dragging)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: 0.85),
                    border: Border.all(color: scheme.primary, width: 3),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: .min,
                      children: [
                        Icon(
                          Icons.file_download_outlined,
                          size: 48,
                          color: scheme.onPrimaryContainer,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.label,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(color: scheme.onPrimaryContainer),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// True on a computer-sized screen, where dragging files in makes sense.
bool canDragFiles(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 600;
