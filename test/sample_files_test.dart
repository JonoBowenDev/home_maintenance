import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home_maintenance/services/sample_files.dart';

void main() {
  test('builds a well-formed one-page PDF', () {
    final bytes = buildSimplePdf(
      title: 'Tax invoice (sample)',
      lines: ['Total \$210.00', 'Brackets (like these) are escaped'],
    );
    final text = latin1.decode(bytes);

    expect(text, startsWith('%PDF-1.4'));
    expect(text.trimRight(), endsWith('%%EOF'));
    expect(text, contains(r'(Tax invoice \(sample\)) Tj'));

    // Every object offset in the cross-reference table must point at the
    // start of that object, or PDF readers complain.
    final xrefAt = int.parse(RegExp(r'startxref\n(\d+)').firstMatch(text)![1]!);
    expect(text.substring(xrefAt), startsWith('xref'));
    final offsets = RegExp(
      r'^(\d{10}) 00000 n $',
      multiLine: true,
    ).allMatches(text).map((m) => int.parse(m[1]!)).toList();
    expect(offsets, hasLength(5));
    for (var i = 0; i < offsets.length; i++) {
      expect(text.substring(offsets[i]), startsWith('${i + 1} 0 obj'));
    }
  });
}
