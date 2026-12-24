import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'picked_file.dart';

/// Shrinks a photo with the browser's own image decoder and a canvas, which
/// is far faster than decoding in Dart.
Future<PickedFile> shrinkPhoto(
  PickedFile file, {
  required String contentType,
  required int maxSide,
  required double quality,
}) async {
  final source = web.Blob(
    [file.bytes.toJS].toJS,
    web.BlobPropertyBag(type: contentType),
  );
  final bitmap = await web.window.createImageBitmap(source).toDart;
  final longest = bitmap.width > bitmap.height ? bitmap.width : bitmap.height;

  // Already small: keep it unless it's a large file in another format.
  if (longest <= maxSide &&
      (contentType == 'image/jpeg' || file.bytes.length < 600 * 1024)) {
    bitmap.close();
    return file;
  }

  final scale = longest > maxSide ? maxSide / longest : 1.0;
  final width = (bitmap.width * scale).round();
  final height = (bitmap.height * scale).round();

  final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement
    ..width = width
    ..height = height;
  final context = canvas.getContext('2d') as web.CanvasRenderingContext2D;
  context.drawImage(bitmap, 0, 0, width.toDouble(), height.toDouble());
  bitmap.close();

  final done = Completer<web.Blob?>();
  canvas.toBlob(
    ((web.Blob? blob) => done.complete(blob)).toJS,
    'image/jpeg',
    quality.toJS,
  );
  final blob = await done.future;
  if (blob == null) return file;
  final buffer = await blob.arrayBuffer().toDart;
  final bytes = Uint8List.view(buffer.toDart);

  // Never make a file bigger.
  if (bytes.length >= file.bytes.length) return file;

  final dot = file.name.lastIndexOf('.');
  final base = dot > 0 ? file.name.substring(0, dot) : file.name;
  return PickedFile(bytes: bytes, name: '$base.jpg', contentType: 'image/jpeg');
}
