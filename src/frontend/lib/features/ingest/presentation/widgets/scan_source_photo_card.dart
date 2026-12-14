import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';

/// Displays the captured source photo (fridge, receipt, or product label)
/// with tap-to-zoom full-screen inspection and a retake action.
class ScanSourcePhotoCard extends StatelessWidget {
  const ScanSourcePhotoCard({
    required this.title,
    required this.retakeLabel,
    required this.onRetake,
    this.sourcePath,
    this.subtitle,
    this.fallbackIcon = AppIcons.image,
    super.key,
  });

  final String? sourcePath;
  final String title;
  final String? subtitle;
  final String retakeLabel;
  final VoidCallback onRetake;
  final IconData fallbackIcon;

  bool get _hasReadablePhoto {
    final path = sourcePath?.trim();
    if (path == null || path.isEmpty) return false;
    if (kIsWeb) return true;
    return File(path).existsSync();
  }

  void _openZoomViewer(BuildContext context, String path) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: _SourceImage(
                      path: path,
                      fit: BoxFit.contain,
                      cacheWidth: 1600,
                      fallbackIcon: fallbackIcon,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: Gap.sm,
                right: Gap.sm,
                child: IconButton.filled(
                  tooltip: MaterialLocalizations.of(ctx).closeButtonTooltip,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.55),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(AppIcons.close),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    final cs = context.colors;
    final path = sourcePath?.trim();
    final hasPhoto = _hasReadablePhoto;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';

    final thumb = ClipRRect(
      borderRadius: Radii.brMd,
      child: Container(
        width: hasPhoto ? 76 : 56,
        height: hasPhoto ? 76 : 56,
        decoration: BoxDecoration(
          color: sweep.subtleFill,
          borderRadius: Radii.brMd,
          border: Border.all(color: sweep.hairline),
        ),
        child: hasPhoto && path != null
            ? Stack(
                fit: StackFit.expand,
                children: [
                  _SourceImage(
                    path: path,
                    fit: BoxFit.cover,
                    cacheWidth: 320,
                    fallbackIcon: fallbackIcon,
                  ),
                  Positioned(
                    right: 4,
                    bottom: 4,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.58),
                        borderRadius: BorderRadius.circular(Radii.pill),
                      ),
                      child: const Icon(
                        AppIcons.search,
                        size: 12,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              )
            : Icon(fallbackIcon, size: 22, color: cs.primary),
      ),
    );

    return Row(
      children: [
        if (hasPhoto && path != null)
          Semantics(
            button: true,
            label: isVi ? 'Xem phóng to ảnh đã chụp' : 'Zoom captured photo',
            child: InkWell(
              borderRadius: Radii.brMd,
              onTap: () => _openZoomViewer(context, path),
              child: thumb,
            ),
          )
        else
          thumb,
        const SizedBox(width: Gap.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    color: sweep.textSecondary,
                  ),
                ),
              ] else if (hasPhoto) ...[
                const SizedBox(height: 2),
                Text(
                  isVi ? 'Chạm vào ảnh để phóng to' : 'Tap photo to zoom',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    color: sweep.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 2),
              GestureDetector(
                onTap: onRetake,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    retakeLabel,
                    style: context.text.bodySmall?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SourceImage extends StatelessWidget {
  const _SourceImage({
    required this.path,
    required this.fit,
    required this.cacheWidth,
    required this.fallbackIcon,
  });

  final String path;
  final BoxFit fit;
  final int cacheWidth;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    Widget fallback(BuildContext ctx, Object err, StackTrace? st) => Container(
      color: ctx.sweep.subtleFill,
      alignment: Alignment.center,
      child: Icon(fallbackIcon, size: 22, color: ctx.colors.primary),
    );

    if (kIsWeb) {
      return Image.network(
        path,
        fit: fit,
        cacheWidth: cacheWidth,
        errorBuilder: fallback,
      );
    }
    return Image.file(
      File(path),
      fit: fit,
      cacheWidth: cacheWidth,
      errorBuilder: fallback,
    );
  }
}
