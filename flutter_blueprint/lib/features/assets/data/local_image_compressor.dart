import 'dart:io';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Result returned after picking and compressing a Contact Card Image on-device.
class CompressedCardImage {
  const CompressedCardImage({
    required this.localPath,
    required this.fileSizeBytes,
    required this.fileName,
  });

  final String localPath;
  final int fileSizeBytes;
  final String fileName;
}

/// Picks a JPG/PNG from the phone gallery and compresses it strictly to <= 500 KB
/// inside `files/aftercall_assets/` (matching Android `FileProvider` `file_paths.xml`).
class LocalImageCompressor {
  LocalImageCompressor({
    ImagePicker? picker,
    Uuid uuid = const Uuid(),
  })  : _picker = picker ?? ImagePicker(),
        _uuid = uuid;

  static const int maxBytes = 512000; // 500 KB
  final ImagePicker _picker;
  final Uuid _uuid;

  Future<CompressedCardImage?> pickAndCompress() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
    );
    if (picked == null) return null;

    final appFilesDir = await getApplicationSupportDirectory();
    final assetsDir = Directory(p.join(appFilesDir.path, 'aftercall_assets'));
    if (!await assetsDir.exists()) {
      await assetsDir.create(recursive: true);
    }

    final fileName = 'card_${_uuid.v4()}.jpg';
    final targetPath = p.join(assetsDir.path, fileName);

    // Iteratively step down JPEG quality until strictly <= 500 KB.
    var quality = 85;
    File? outputFile;

    while (quality >= 25) {
      final result = await FlutterImageCompress.compressAndGetFile(
        picked.path,
        targetPath,
        quality: quality,
        minWidth: 1080,
        minHeight: 1080,
        format: CompressFormat.jpeg,
      );

      if (result != null) {
        final candidate = File(result.path);
        final size = await candidate.length();
        outputFile = candidate;
        if (size <= maxBytes) {
          return CompressedCardImage(
            localPath: candidate.path,
            fileSizeBytes: size,
            fileName: fileName,
          );
        }
      }
      quality -= 15;
    }

    if (outputFile != null) {
      final finalSize = await outputFile.length();
      if (finalSize <= maxBytes) {
        return CompressedCardImage(
          localPath: outputFile.path,
          fileSizeBytes: finalSize,
          fileName: fileName,
        );
      }
      await outputFile.delete();
    }

    throw StateError('Unable to compress image under 500 KB.');
  }

  Future<void> deleteLocalImage(String? path) async {
    if (path == null || path.isEmpty) return;
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
