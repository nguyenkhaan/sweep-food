import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:sweepfood/features/auth/presentation/controllers/avatar_image.dart';

void main() {
  test('re-encodes and bounds a large image as JPEG', () {
    final input = image.encodePng(image.Image(width: 1024, height: 256));
    final output = base64Decode(encodeAvatarJpeg(input));
    final decoded = image.decodeJpg(output)!;
    expect(decoded.width, 512);
    expect(decoded.height, 128);
  });

  test('rejects oversized and undecodable inputs', () {
    expect(() => encodeAvatarJpeg(Uint8List(avatarInputLimit + 1)), throwsFormatException);
    expect(() => encodeAvatarJpeg(Uint8List.fromList([1, 2, 3])), throwsFormatException);
  });
}
