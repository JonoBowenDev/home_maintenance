import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'picked_file.dart';

/// Builds a simple one-page PDF with a title and lines of text, using only
/// the standard Helvetica font. Enough to show how attached PDFs look.
Uint8List buildSimplePdf({required String title, required List<String> lines}) {
  String escape(String text) => text
      .replaceAll(r'\', r'\\')
      .replaceAll('(', r'\(')
      .replaceAll(')', r'\)')
      // Keep to plain characters the standard font can show.
      .replaceAll(RegExp(r'[^\x20-\x7E]'), '-');

  final content = StringBuffer()
    ..writeln('BT')
    ..writeln('/F1 22 Tf')
    ..writeln('72 760 Td')
    ..writeln('(${escape(title)}) Tj')
    ..writeln('/F1 12 Tf')
    ..writeln('0 -36 Td');
  for (final line in lines) {
    content
      ..writeln('(${escape(line)}) Tj')
      ..writeln('0 -20 Td');
  }
  content.writeln('ET');
  final stream = content.toString();

  final objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>',
    '<< /Length ${latin1.encode(stream).length} >>\nstream\n${stream}endstream',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];

  final out = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(latin1.encode(out.toString()).length);
    out.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
  }
  final xrefAt = latin1.encode(out.toString()).length;
  out
    ..write('xref\n0 ${objects.length + 1}\n')
    ..write('0000000000 65535 f \n');
  for (final offset in offsets) {
    out.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  out.write(
    'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
    'startxref\n$xrefAt\n%%EOF\n',
  );
  return Uint8List.fromList(latin1.encode(out.toString()));
}

/// Draws a simple illustrated "photo" of a hot water system, labelled with
/// [caption], as a PNG. Used for the sample job's history.
Future<PickedFile> drawSamplePhoto({
  required String caption,
  required String fileName,
  required Color sky,
  bool sediment = false,
}) async {
  const width = 800.0;
  const height = 600.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, width, height));

  // Wall and ground.
  canvas
    ..drawRect(
      const Rect.fromLTWH(0, 0, width, height),
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, const Offset(0, height), [
          sky,
          Color.lerp(sky, Colors.white, 0.6)!,
        ]),
    )
    ..drawRect(
      const Rect.fromLTWH(0, 470, width, 130),
      Paint()..color = const Color(0xFF8D9A8A),
    );

  // The tank, with pipes and a relief valve.
  final tank = RRect.fromRectAndRadius(
    const Rect.fromLTWH(300, 110, 200, 360),
    const Radius.circular(40),
  );
  canvas
    ..drawRRect(tank, Paint()..color = const Color(0xFFE6E8EA))
    ..drawRRect(
      tank,
      Paint()
        ..color = const Color(0xFF6B7178)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    )
    ..drawRect(
      const Rect.fromLTWH(340, 60, 24, 60),
      Paint()..color = const Color(0xFFB87333),
    )
    ..drawRect(
      const Rect.fromLTWH(436, 60, 24, 60),
      Paint()..color = const Color(0xFFB87333),
    )
    ..drawCircle(
      const Offset(400, 190),
      22,
      Paint()..color = const Color(0xFFD32F2F),
    );
  if (sediment) {
    canvas.drawRect(
      const Rect.fromLTWH(560, 400, 160, 60),
      Paint()..color = const Color(0xFF9E8A6E),
    );
  }

  // Caption strip.
  canvas.drawRect(
    const Rect.fromLTWH(0, 520, width, 80),
    Paint()..color = const Color(0xCC000000),
  );
  final paragraph =
      (ui.ParagraphBuilder(
              ui.ParagraphStyle(textAlign: TextAlign.center, fontSize: 30),
            )
            ..pushStyle(ui.TextStyle(color: Colors.white))
            ..addText(caption))
          .build()
        ..layout(const ui.ParagraphConstraints(width: width));
  canvas.drawParagraph(paragraph, Offset(0, 560 - paragraph.height / 2));

  final image = await recorder.endRecording().toImage(
    width.toInt(),
    height.toInt(),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return PickedFile(
    bytes: data!.buffer.asUint8List(),
    name: fileName,
    contentType: 'image/png',
  );
}
