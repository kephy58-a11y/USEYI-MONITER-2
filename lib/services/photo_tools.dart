import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Photos are shrunk to a small JPEG so they sync quickly and cheaply
/// (roughly 20-40 KB each instead of several MB).
const int kPhotoMaxSide = 480;
const int kPhotoQuality = 72;

/// Runs in a background isolate so the screen never freezes.
Uint8List? shrinkPhotoBytes(Uint8List bytes) {
  try {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    var image = img.bakeOrientation(decoded);
    final longest = image.width > image.height ? image.width : image.height;
    if (longest > kPhotoMaxSide) {
      image = image.width >= image.height
          ? img.copyResize(image, width: kPhotoMaxSide)
          : img.copyResize(image, height: kPhotoMaxSide);
    }
    return Uint8List.fromList(img.encodeJpg(image, quality: kPhotoQuality));
  } catch (_) {
    return null;
  }
}

/// Returns a small base64 JPEG for [photoBase64]. Photos that are already
/// small are returned unchanged. If the photo cannot be read it is returned
/// unchanged too (callers that sync check the final size themselves).
Future<String> shrinkPhotoBase64(String photoBase64) async {
  if (photoBase64.isEmpty) return '';
  try {
    final bytes = base64Decode(photoBase64);
    if (bytes.length <= 60 * 1024) return photoBase64;
    final out = await compute(shrinkPhotoBytes, bytes);
    if (out == null) return photoBase64;
    return base64Encode(out);
  } catch (_) {
    return photoBase64;
  }
}
