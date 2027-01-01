import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'picked_file.dart';

/// Shrinks a photo with the browser's own image decoder and a canvas, which
/// is far faster than decoding in Dart.
///
/// Every photo is redrawn, even a small one: the canvas holds only the
/// picture, so the hidden location and camera details are left behind.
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

  // A small PNG, such as a screenshot, stays a PNG to keep it sharp.
  final keepPng =
      contentType == 'image/png' &&
      longest <= maxSide &&
      file.bytes.length < 600 * 1024;
  final newType = keepPng ? 'image/png' : 'image/jpeg';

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
    newType,
    quality.toJS,
  );
  final blob = await done.future;
  if (blob == null) return file;
  final buffer = await blob.arrayBuffer().toDart;
  final bytes = Uint8List.view(buffer.toDart);

  final dot = file.name.lastIndexOf('.');
  final base = dot > 0 ? file.name.substring(0, dot) : file.name;
  return PickedFile(
    bytes: bytes,
    name: keepPng ? file.name : '$base.jpg',
    contentType: newType,
  );
}
