// Draws the app's web icons and writes them into web/ and web/icons/.
//
// Run with:  flutter test tool/make_icons_test.dart
//
// It is a "test" only so it can use Flutter's drawing engine; it isn't part
// of the normal test run (which only looks in test/).

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

const _green = ui.Color(0xFF2E7D5B);
const _white = ui.Color(0xFFFFFFFF);
const _accent = ui.Color(0xFFFFC857);

/// A white house outline with a yellow tick inside, on green. [inset] is
/// the share of the size kept clear around the drawing (maskable icons need
/// about 10% each side, since phones crop them to a circle or squircle).
Future<List<int>> _draw(
  int size, {
  required bool rounded,
  double inset = 0.18,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final s = size.toDouble();
  final paint = ui.Paint()..color = _green;
  if (rounded) {
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(
        ui.Rect.fromLTWH(0, 0, s, s),
        ui.Radius.circular(s * 0.22),
      ),
      paint,
    );
  } else {
    canvas.drawRect(ui.Rect.fromLTWH(0, 0, s, s), paint);
  }

  final left = s * inset;
  final right = s * (1 - inset);
  final top = s * (inset + 0.02);
  final bottom = s * (1 - inset);
  final mid = s / 2;
  final eaves = top + (bottom - top) * 0.42;
  final stroke = s * 0.075;

  final house = ui.Path()
    ..moveTo(left, eaves)
    ..lineTo(mid, top)
    ..lineTo(right, eaves)
    ..moveTo(left + stroke * 0.9, eaves - stroke * 0.2)
    ..lineTo(left + stroke * 0.9, bottom)
    ..lineTo(right - stroke * 0.9, bottom)
    ..lineTo(right - stroke * 0.9, eaves - stroke * 0.2);
  canvas.drawPath(
    house,
    ui.Paint()
      ..color = _white
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round,
  );

  final tickTop = eaves + (bottom - eaves) * 0.18;
  final tickBottom = bottom - (bottom - eaves) * 0.22;
  final tick = ui.Path()
    ..moveTo(mid - s * 0.12, (tickTop + tickBottom) / 2)
    ..lineTo(mid - s * 0.03, tickBottom)
    ..lineTo(mid + s * 0.13, tickTop);
  canvas.drawPath(
    tick,
    ui.Paint()
      ..color = _accent
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = stroke * 0.95
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round,
  );

  final image = await recorder.endRecording().toImage(size, size);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  test('writes the web icons', () async {
    final files = {
      'web/favicon.png': await _draw(32, rounded: true, inset: 0.14),
      'web/icons/Icon-192.png': await _draw(192, rounded: false),
      'web/icons/Icon-512.png': await _draw(512, rounded: false),
      'web/icons/Icon-maskable-192.png': await _draw(
        192,
        rounded: false,
        inset: 0.24,
      ),
      'web/icons/Icon-maskable-512.png': await _draw(
        512,
        rounded: false,
        inset: 0.24,
      ),
      'web/icons/apple-touch-icon.png': await _draw(180, rounded: false),
    };
    for (final MapEntry(:key, :value) in files.entries) {
      File(key).writeAsBytesSync(value);
    }
  });
}
