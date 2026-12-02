import 'package:flutter/material.dart';

/// Renders a local Microsoft Fluent 3D WebP food/allergen icon with
/// DPR-aware `cacheWidth` and `ExcludeSemantics` (paired card provides text).
class Food3dIcon extends StatelessWidget {
  const Food3dIcon(this.assetKey, {this.size = 32, super.key});

  final String assetKey;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cachePx = (size * dpr).round().clamp(32, 256);

    return ExcludeSemantics(
      child: Image.asset(
        'assets/icons/food_3d/$assetKey.webp',
        width: size,
        height: size,
        cacheWidth: cachePx,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, __, ___) => SizedBox(width: size, height: size),
      ),
    );
  }
}
