import 'dart:typed_data';

/// A photo or file the person picked, read into memory.
///
/// Files are read as bytes, never through `dart:io`, so this works on the web.
final class PickedFile {
  const PickedFile({required this.bytes, required this.name, this.contentType});

  final Uint8List bytes;
  final String name;
  final String? contentType;
}

/// A best guess at a file's type from its name, for files the browser
/// didn't label.
String? contentTypeFromName(String name) {
  final dot = name.lastIndexOf('.');
  if (dot < 0) return null;
  return switch (name.substring(dot + 1).toLowerCase()) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'gif' => 'image/gif',
    'webp' => 'image/webp',
    'heic' => 'image/heic',
    'pdf' => 'application/pdf',
    'txt' => 'text/plain',
    'csv' => 'text/csv',
    'doc' => 'application/msword',
    'docx' =>
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xls' => 'application/vnd.ms-excel',
    'xlsx' =>
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    _ => null,
  };
}
