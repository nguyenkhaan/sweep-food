import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/media/ingredient_photo.dart';

/// Only display inline crops. Never fetch an arbitrary URL from a batch.
class IngredientThumbnail extends StatefulWidget {
  const IngredientThumbnail({
    super.key,
    required this.mediaUrl,
    required this.fallback,
    this.size = 44,
  });
  final String? mediaUrl;
  final Widget fallback;
  final double size;

  @override
  State<IngredientThumbnail> createState() => _IngredientThumbnailState();
}

class _IngredientThumbnailState extends State<IngredientThumbnail> {
  Uint8List? _bytes;
  @override
  void initState() {
    super.initState();
    _bytes = _decode(widget.mediaUrl);
  }

  @override
  void didUpdateWidget(IngredientThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mediaUrl != widget.mediaUrl) {
      _bytes = _decode(widget.mediaUrl);
    }
  }

  Uint8List? _decode(String? url) {
    if (url == null ||
        url.length > maxThumbnailLength ||
        !url.startsWith(thumbnailPrefix)) {
      return null;
    }
    try {
      final bytes = base64Decode(url.substring(thumbnailPrefix.length));
      return bytes.length > 2 && bytes[0] == 255 && bytes[1] == 216
          ? bytes
          : null;
    } on FormatException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes == null) return widget.fallback;
    return ClipRRect(
      borderRadius: Radii.brMd,
      child: Image.memory(
        bytes,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => widget.fallback,
      ),
    );
  }
}
