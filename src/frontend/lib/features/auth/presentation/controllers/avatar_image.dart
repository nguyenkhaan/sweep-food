import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as image;

const avatarInputLimit = 5 * 1024 * 1024;

/// Re-encode a bounded input as a small, metadata-free JPEG.
String encodeAvatarJpeg(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > avatarInputLimit) {
    throw const FormatException('Invalid image size');
  }
  final decoder = image.findDecoderForData(bytes);
  final info = decoder?.startDecode(bytes);
  if (info == null || info.width <= 0 || info.height <= 0 ||
      info.width * info.height > 40000000) {
    throw const FormatException('Invalid image');
  }
  final decoded = decoder!.decode(bytes);
  if (decoded == null) throw const FormatException('Invalid image');
  final oriented = image.bakeOrientation(decoded);
  final resized = oriented.width > 512 || oriented.height > 512
      ? image.copyResize(
          oriented,
          width: oriented.width >= oriented.height ? 512 : null,
          height: oriented.height > oriented.width ? 512 : null,
        )
      : oriented;
  final encoded = image.encodeJpg(resized, quality: 85);
  if (encoded.length > 524288) throw const FormatException('Image too large');
  return base64Encode(encoded);
}
