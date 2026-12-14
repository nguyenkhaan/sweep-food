import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:sweepfood/app/theme/app_colors.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';

/// Displays a remote recipe image with smooth fade-in, optional [Hero]
/// transition, and graceful fallback to a warm culinary placeholder if
/// [imageUrl] is null/empty or fails to load.
///
/// Limits decode memory overhead via [cacheWidth] (sized to display width).
class RecipeImage extends StatelessWidget {
  const RecipeImage({
    this.imageUrl,
    this.imageProvider,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.iconSize,
    this.iconColor,
    this.backgroundColor,
    this.borderRadius,
    this.heroTag,
    super.key,
  });

  final String? imageUrl;
  final ImageProvider? imageProvider;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double? iconSize;
  final Color? iconColor;
  final Color? backgroundColor;
  final BorderRadius? borderRadius;
  final Object? heroTag;

  Widget _fadeInFrame(
    BuildContext context,
    Widget child,
    int? frame,
    bool wasSynchronouslyLoaded,
  ) {
    final placeholder = _RecipeImagePlaceholder(
      width: width,
      height: height,
      iconSize: iconSize,
      iconColor: iconColor,
      backgroundColor: backgroundColor,
    );
    if (wasSynchronouslyLoaded || MediaQuery.disableAnimationsOf(context)) {
      return frame == null ? placeholder : child;
    }
    return Stack(
      fit: StackFit.passthrough,
      children: [
        if (frame == null) placeholder,
        AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: AppMotion.resolve(
            context,
            const Duration(milliseconds: 220),
          ),
          curve: Curves.easeOut,
          child: child,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    final hasProvider = imageProvider != null;
    final hasUrl = url != null && url.isNotEmpty;
    final placeholder = _RecipeImagePlaceholder(
      width: width,
      height: height,
      iconSize: iconSize,
      iconColor: iconColor,
      backgroundColor: backgroundColor,
    );

    Widget content;
    if (!hasProvider && !hasUrl) {
      content = placeholder;
    } else {
      content = LayoutBuilder(
        builder: (context, constraints) {
          final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
          int? targetCacheWidth;
          if (width != null && width!.isFinite && width! > 0) {
            targetCacheWidth = (width! * dpr).round();
          } else if (constraints.hasBoundedWidth &&
              constraints.maxWidth.isFinite &&
              constraints.maxWidth > 0) {
            targetCacheWidth = (constraints.maxWidth * dpr).round();
          }

          if (hasProvider) {
            return Image(
              image: imageProvider!,
              width: width,
              height: height,
              fit: fit,
              frameBuilder: _fadeInFrame,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return placeholder;
              },
              errorBuilder: (context, error, stackTrace) => placeholder,
            );
          }

          return Image.network(
            url!,
            width: width,
            height: height,
            fit: fit,
            cacheWidth: targetCacheWidth?.clamp(1, 1600),
            frameBuilder: _fadeInFrame,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return placeholder;
            },
            errorBuilder: (context, error, stackTrace) => placeholder,
          );
        },
      );
    }

    if (borderRadius != null) {
      content = ClipRRect(borderRadius: borderRadius!, child: content);
    }

    if (heroTag != null) {
      content = Hero(tag: heroTag!, child: content);
    }
    return content;
  }
}

class _RecipeImagePlaceholder extends StatelessWidget {
  const _RecipeImagePlaceholder({
    this.width,
    this.height,
    this.iconSize,
    this.iconColor,
    this.backgroundColor,
  });

  final double? width;
  final double? height;
  final double? iconSize;
  final Color? iconColor;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final sweep = Theme.of(context).extension<SweepColors>();
    final colors = Theme.of(context).colorScheme;
    final bg = backgroundColor ?? sweep?.subtleFill ?? colors.surfaceContainer;
    final fg = iconColor ?? sweep?.textTertiary ?? colors.onSurfaceVariant;
    return Container(
      width: width,
      height: height,
      color: bg,
      alignment: Alignment.center,
      child: LayoutBuilder(
        builder: (context, bounds) {
          if (bounds.maxWidth < 100 || bounds.maxHeight < 70) {
            return ExcludeSemantics(
              child: Icon(AppIcons.utensils, size: iconSize ?? 32, color: fg),
            );
          }
          return SvgPicture.asset(
            'assets/illustrations/kitchen_bowl.svg',
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          );
        },
      ),
    );
  }
}
