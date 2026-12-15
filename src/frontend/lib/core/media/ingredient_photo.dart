import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

const thumbnailPrefix = 'data:image/jpeg;base64,';
const maxThumbnailLength = 12288;
const _side = 144;

/// Coordinates refer to the upright image, never to the camera preview.
Future<ui.Image> openIngredientPhoto(String path) async {
  final bytes = await XFile(path).readAsBytes();
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromUint8List(bytes),
    getTargetSize: (w, h) {
      if (math.max(w, h) <= 2048) return const ui.TargetImageSize();
      return w >= h
          ? const ui.TargetImageSize(width: 2048)
          : const ui.TargetImageSize(height: 2048);
    },
  );
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

ui.Size photoSize(ui.Image image) =>
    ui.Size(image.width.toDouble(), image.height.toDouble());

ui.Rect squareCrop(ui.Size size, ui.Offset center, double requestedSide) {
  final side = requestedSide
      .clamp(size.shortestSide / 16, size.shortestSide)
      .toDouble();
  return ui.Rect.fromLTWH(
    (center.dx - side / 2).clamp(0.0, size.width - side).toDouble(),
    (center.dy - side / 2).clamp(0.0, size.height - side).toDouble(),
    side,
    side,
  );
}

ui.Rect initialCrop(ui.Size size, List<double>? box) {
  if (box case [final x, final y, final w, final h]) {
    final center = ui.Offset(
      (x + w / 2) * size.width,
      (y + h / 2) * size.height,
    );
    return squareCrop(size, center, math.max(w * size.width, h * size.height));
  }
  return squareCrop(size, size.center(ui.Offset.zero), size.shortestSide);
}

List<double> normalizedCrop(ui.Size size, ui.Rect rect) => [
  rect.left / size.width,
  rect.top / size.height,
  rect.width / size.width,
  rect.height / size.height,
];

/// Rasterize only the selected pixels. The original photo and its EXIF metadata
/// are never embedded in the batch.
Future<Uint8List> _pixels(ui.Image image, ui.Rect crop) async {
  final recorder = ui.PictureRecorder();
  const side = _side * 1.0;
  ui.Canvas(recorder).drawImageRect(
    image,
    crop,
    const ui.Rect.fromLTWH(0, 0, side, side),
    ui.Paint()..filterQuality = ui.FilterQuality.medium,
  );
  final picture = recorder.endRecording();
  try {
    final tile = await picture.toImage(_side, _side);
    try {
      final data = await tile.toByteData();
      if (data == null) {
        throw const FormatException('Unable to read cropped pixels');
      }
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      tile.dispose();
    }
  } finally {
    picture.dispose();
  }
}

String _jpeg(Uint8List rgba) {
  final image = img.Image.fromBytes(
    width: _side,
    height: _side,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  for (final quality in [82, 65, 45, 25]) {
    final encoded =
        thumbnailPrefix + base64Encode(img.encodeJpg(image, quality: quality));
    if (encoded.length <= maxThumbnailLength) return encoded;
  }
  throw const FormatException('Thumbnail exceeds inventory limit');
}

Future<String> encodeCrop(ui.Image image, ui.Rect rect) async =>
    compute(_jpeg, await _pixels(image, rect));

List<String?> _encodeTiles(List<Uint8List?> tiles) => [
  for (final tile in tiles) tile == null ? null : _jpeg(tile),
];

Future<List<String?>> cropIngredients(
  String path,
  List<List<double>?> boxes,
) async {
  final original = await openIngredientPhoto(path);
  final tiles = <Uint8List?>[];
  try {
    for (final box in boxes) {
      tiles.add(
        box == null
            ? null
            : await _pixels(original, initialCrop(photoSize(original), box)),
      );
    }
  } finally {
    original.dispose();
  }
  return compute(_encodeTiles, tiles);
}
