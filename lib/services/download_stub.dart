import 'dart:typed_data';

/// Used in tests and on platforms without a browser: records the last file.
Uint8List? lastSavedBytes;
String? lastSavedName;

Future<void> saveFile(
  Uint8List bytes,
  String fileName,
  String contentType,
) async {
  lastSavedBytes = bytes;
  lastSavedName = fileName;
}
