import 'picked_file.dart';

/// Outside a browser (in tests), photos are kept as they are.
Future<PickedFile> shrinkPhoto(
  PickedFile file, {
  required String contentType,
  required int maxSide,
  required double quality,
}) async => file;
