@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:home_maintenance/services/image_shrink.dart';
import 'package:home_maintenance/services/picked_file.dart';
import 'package:web/web.dart' as web;

/// Uses the browser's own canvas, so it runs only with:
/// flutter test --platform chrome test/image_shrink_test.dart
Future<Uint8List> _drawn(String type, int side) async {
  final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement
    ..width = side
    ..height = side;
  (canvas.getContext('2d') as web.CanvasRenderingContext2D).fillRect(
    0,
    0,
    5,
    5,
  );
  final data = await web.window.fetch(canvas.toDataURL(type).toJS).toDart;
  return (await data.arrayBuffer().toDart).toDart.asUint8List();
}

/// A JPEG with a hidden Exif block, where phones put the GPS location.
Future<Uint8List> _jpegWithLocation(int side) async {
  final plain = await _drawn('image/jpeg', side);
  final hidden = 'Exif\u0000\u0000GPS-27.4698'.codeUnits;
  return Uint8List.fromList([
    ...plain.take(2),
    0xFF, 0xE1, 0, hidden.length + 2, //
    ...hidden,
    ...plain.skip(2),
  ]);
}

void main() {
  for (final side in [40, 2000]) {
    test('removes the hidden location from a $side px photo', () async {
      final bytes = await _jpegWithLocation(side);
      expect(String.fromCharCodes(bytes), contains('GPS-27.4698'));

      final result = await shrinkPhoto(
        PickedFile(bytes: bytes, name: 'house.jpg', contentType: 'image/jpeg'),
      );

      expect(String.fromCharCodes(result.bytes), isNot(contains('GPS-27')));
      expect(String.fromCharCodes(result.bytes), isNot(contains('Exif')));
      expect(result.bytes.take(2), [0xFF, 0xD8]);
      expect(result.name, 'house.jpg');
    });
  }

  test('a small PNG stays a PNG, and other files are untouched', () async {
    final png = await shrinkPhoto(
      PickedFile(bytes: await _drawn('image/png', 40), name: 'screen.png'),
    );
    expect(png.contentType, 'image/png');
    expect(png.bytes.skip(1).take(3), 'PNG'.codeUnits);

    final pdf = PickedFile(bytes: Uint8List(3), name: 'receipt.pdf');
    expect(await shrinkPhoto(pdf), same(pdf));
  });
}
