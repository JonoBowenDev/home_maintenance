import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart' hide PickedFile;

import 'image_shrink.dart';
import 'picked_file.dart';

/// Photos are shrunk before upload to stay inside the 1 GB of free storage:
/// about 1600 pixels on the long side at 80% quality is plenty for a record
/// of a job and is usually a few hundred KB.
const _maxPhotoSide = 1600.0;
const _photoQuality = 80;

/// Lets the person choose one or more photos (on an iPhone this also offers
/// the camera). Returns an empty list if they cancel.
Future<List<PickedFile>> pickPhotos() async {
  final images = await ImagePicker().pickMultiImage(
    maxWidth: _maxPhotoSide,
    maxHeight: _maxPhotoSide,
    imageQuality: _photoQuality,
  );
  return [
    for (final image in images)
      PickedFile(
        bytes: await image.readAsBytes(),
        name: image.name,
        contentType: image.mimeType,
      ),
  ];
}

/// Lets the person choose any file, such as a quote or receipt PDF.
/// Returns null if they cancel. A photo chosen this way is treated like any
/// other photo, so its hidden location is removed too.
Future<PickedFile?> pickAnyFile() async {
  final file = await FilePicker.pickFile();
  if (file == null) return null;
  return shrinkPhoto(
    PickedFile(
      bytes: await file.readAsBytes(),
      name: file.name,
      contentType: file.xFile.mimeType,
    ),
  );
}
