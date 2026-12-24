import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/due_rules.dart';
import '../domain/local_date.dart';
import '../domain/models.dart';

/// Everything the exported record covers.
final class RecordData {
  const RecordData({
    required this.today,
    required this.categories,
    required this.jobs,
    required this.completions,
    required this.attachments,
    required this.assets,
    required this.contacts,
  });

  final LocalDate today;
  final List<Category> categories;
  final List<Job> jobs;
  final List<Completion> completions;
  final List<Attachment> attachments;
  final List<Asset> assets;
  final List<Contact> contacts;
}

/// Builds a PDF of all completed work, by category and job, with dates,
/// who did it, costs, notes and photos, plus the appliance list. Useful when
/// selling the house, or for insurance and warranty claims.
///
/// [loadFile] fetches a stored file's bytes. Photos that can't be read
/// (such as HEIC) are listed by name instead.
Future<Uint8List> buildMaintenanceRecord(
  RecordData data, {
  required Future<Uint8List> Function(String storagePath) loadFile,
  bool includePhotos = true,
}) async {
  final contactsById = {for (final c in data.contacts) c.id: c};
  final doc = pw.Document(
    title: 'Home maintenance record',
    creator: 'Home Maintenance',
  );

  final images = <String, pw.ImageProvider>{};
  if (includePhotos) {
    for (final a in data.attachments) {
      if (a.completionId == null || !a.isImage) continue;
      final type = (a.contentType ?? '').toLowerCase();
      final name = a.fileName.toLowerCase();
      final readable =
          type.contains('jpeg') ||
          type.contains('png') ||
          name.endsWith('.jpg') ||
          name.endsWith('.jpeg') ||
          name.endsWith('.png');
      if (!readable) continue;
      try {
        images[a.id] = pw.MemoryImage(await loadFile(a.storagePath));
      } catch (_) {
        // Listed by name below instead.
      }
    }
  }

  final done = [...data.completions]
    ..sort((a, b) => a.doneOn.compareTo(b.doneOn));
  final total = done.fold<double>(0, (sum, c) => sum + (c.cost ?? 0));

  final small = pw.TextStyle(fontSize: 9, color: PdfColors.grey700);
  final body = const pw.TextStyle(fontSize: 10);

  final content = <pw.Widget>[
    pw.Header(level: 0, child: pw.Text(_t('Home maintenance record'))),
    pw.Text(
      _t(
        'Made ${_date(data.today)}. ${done.length} completed '
        '${done.length == 1 ? 'job' : 'jobs'}'
        '${done.isEmpty ? '' : ' from ${_date(done.first.doneOn)} to ${_date(done.last.doneOn)}'}'
        '${total > 0 ? ', ${formatMoney(total)} recorded in costs' : ''}.',
      ),
      style: body,
    ),
  ];

  final assets = data.assets.where((a) => !a.isArchived).toList();
  if (assets.isNotEmpty) {
    content
      ..add(pw.Header(level: 1, child: pw.Text('Appliances')))
      ..add(
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(fontSize: 9, fontWeight: .bold),
          cellStyle: const pw.TextStyle(fontSize: 9),
          headers: [
            'Appliance',
            'Make and model',
            'Serial',
            'Bought',
            'Warranty to',
          ],
          data: [
            for (final a in assets)
              [
                _t(a.name),
                _t([a.make, a.model].where((s) => s.isNotEmpty).join(' ')),
                _t(a.serialNumber),
                a.purchasedOn == null ? '' : _date(a.purchasedOn!),
                a.warrantyUntil == null ? '' : _date(a.warrantyUntil!),
              ],
          ],
        ),
      );
  }

  for (final category in data.categories) {
    final jobs =
        data.jobs
            .where(
              (j) =>
                  j.categoryId == category.id &&
                  done.any((c) => c.jobId == j.id),
            )
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    if (jobs.isEmpty) continue;
    content.add(pw.Header(level: 1, child: pw.Text(_t(category.name))));
    for (final job in jobs) {
      content.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 6, bottom: 2),
          child: pw.Text(
            _t(job.name),
            style: pw.TextStyle(fontSize: 12, fontWeight: .bold),
          ),
        ),
      );
      content.add(
        pw.Text(
          _t(
            '${describeSchedule(job.schedule)}'
            '${job.isArchived ? ' (archived)' : ''}',
          ),
          style: small,
        ),
      );
      for (final c in done.where((c) => c.jobId == job.id)) {
        final who = contactsById[c.contactId];
        final files = data.attachments.where((a) => a.completionId == c.id);
        final photos = [for (final f in files) ?images[f.id]];
        final others = [
          for (final f in files)
            if (!images.containsKey(f.id)) f.fileName,
        ];
        content.add(
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 6, left: 8),
            padding: const pw.EdgeInsets.only(left: 8),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                left: pw.BorderSide(color: PdfColors.green700, width: 2),
              ),
            ),
            child: pw.Column(
              crossAxisAlignment: .start,
              children: [
                pw.Text(
                  _t(
                    [
                      _date(c.doneOn),
                      if (who != null)
                        'by ${who.name}${who.trade.isEmpty ? '' : ' (${who.trade})'}',
                      if (c.cost != null) formatMoney(c.cost!),
                    ].join('  -  '),
                  ),
                  style: pw.TextStyle(fontSize: 10, fontWeight: .bold),
                ),
                if (c.notes.isNotEmpty) pw.Text(_t(c.notes), style: body),
                if (others.isNotEmpty)
                  pw.Text(_t('Files: ${others.join(', ')}'), style: small),
                if (photos.isNotEmpty)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 4),
                    child: pw.Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final image in photos)
                          pw.SizedBox(
                            width: 110,
                            height: 110,
                            child: pw.Image(image, fit: .cover),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      }
    }
  }

  if (done.isEmpty) {
    content.add(
      pw.Padding(
        padding: const pw.EdgeInsets.only(top: 24),
        child: pw.Text('Nothing has been marked as done yet.', style: body),
      ),
    );
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Page ${context.pageNumber} of ${context.pagesCount}',
          style: small,
        ),
      ),
      build: (context) => content,
    ),
  );
  return doc.save();
}

String _date(LocalDate d) =>
    '${d.day} ${shortMonthNames[d.month - 1]} ${d.year}';

/// The built-in PDF fonts only cover Western European letters, so swap the
/// common characters outside that for plain ones.
String _t(String text) {
  const swaps = {
    '\u2013': '-',
    '\u2014': '-',
    '\u2018': "'",
    '\u2019': "'",
    '\u201C': '"',
    '\u201D': '"',
    '\u2026': '...',
    '\u2022': '-',
  };
  final out = StringBuffer();
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    if (swaps.containsKey(char)) {
      out.write(swaps[char]);
    } else if (rune < 256) {
      out.write(char);
    } else {
      out.write('?');
    }
  }
  return out.toString();
}
