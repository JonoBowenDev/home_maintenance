import 'dart:typed_data';

import 'download_stub.dart'
    if (dart.library.js_interop) 'download_web.dart'
    as impl;

/// Saves [bytes] as a file called [fileName] through the browser's normal
/// download, such as the exported maintenance record.
Future<void> saveFile(Uint8List bytes, String fileName, String contentType) =>
    impl.saveFile(bytes, fileName, contentType);
