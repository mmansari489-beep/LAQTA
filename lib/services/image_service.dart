import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/services/api_client.dart';

class PickedVideo {
  const PickedVideo({required this.path, required this.name});

  final String path;
  final String name;
}

class PickedPhoto {
  const PickedPhoto({
    required this.bytes,
    required this.path,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String path;
  final String mimeType;
}

/// Camera / gallery with on-pick compression.
///
/// Android permissions: `ImagePicker.camera` hands off to the system camera app
/// (ACTION_IMAGE_CAPTURE) and the gallery uses the system Photo Picker, so the
/// app needs NO runtime permission and does not declare CAMERA/READ_MEDIA_*.
class ImageService {
  ImageService([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  /// Longest side after compression. 1280px is plenty for the vision model.
  static const maxSide = 1280.0;
  static const jpegQuality = 80;

  final ImagePicker _picker;

  /// [side] overrides the longest side (small for shop logos).
  Future<PickedPhoto?> pick(ImageSource source, {double side = maxSide}) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: side,
        maxHeight: side,
        imageQuality: jpegQuality,
        requestFullMetadata: false,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      final lower = file.path.toLowerCase();
      final mime = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
          ? 'image/webp'
          : 'image/jpeg';
      return PickedPhoto(bytes: bytes, path: file.path, mimeType: mime);
    } on PlatformException {
      throw ApiException(
        source == ImageSource.camera
            ? AppStrings.errCamera
            : AppStrings.errGallery,
      );
    }
  }

  /// Gallery or camera video. Works on web (blob URL) and Android (file path).
  Future<PickedVideo?> pickVideo(ImageSource source) async {
    try {
      final file = await _picker.pickVideo(source: source);
      if (file == null) return null;
      return PickedVideo(path: file.path, name: file.name);
    } on PlatformException {
      throw ApiException(
        source == ImageSource.camera
            ? AppStrings.errCamera
            : AppStrings.errGallery,
      );
    }
  }
}
