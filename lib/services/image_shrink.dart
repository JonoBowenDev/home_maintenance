import 'picked_file.dart';
import 'image_shrink_stub.dart'
    if (dart.library.js_interop) 'image_shrink_web.dart'
    as impl;

/// The longest side, in pixels, a stored photo is shrunk to.
const maxPhotoSide = 1600;

/// JPEG quality for shrunk photos, from 0 to 1.
const photoQuality = 0.8;

/// Shrinks a photo to about [maxPhotoSide] pixels as a JPEG, to stay inside
/// the 1 GB of free storage, and removes the details phones hide in photos,
/// such as the GPS location of the house and when it was taken. Files that aren't photos, and photos the
/// browser can't read (such as HEIC on Windows), are returned unchanged.
///
/// `image_picker` already shrinks photos picked with "Add photos"; this is
/// for photos dragged in from a folder or picked with "Add file".
Future<PickedFile> shrinkPhoto(PickedFile file) async {
  final type = file.contentType ?? contentTypeFromName(file.name);
  final isPhoto =
      type != null && type.startsWith('image/') && type != 'image/gif';
  if (!isPhoto) return file;
  try {
    return await impl.shrinkPhoto(
      file,
      contentType: type,
      maxSide: maxPhotoSide,
      quality: photoQuality,
    );
  } catch (_) {
    return file;
  }
}
