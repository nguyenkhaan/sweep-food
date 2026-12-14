import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_page_header.dart';

/// Light-icon status bar overlay for deep-emerald branded hero screens
/// (`WelcomeScreen`, `AuthSplitScaffold`).
class HeroSystemOverlay extends StatelessWidget {
  const HeroSystemOverlay({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: cs.surfaceContainerLowest,
        systemNavigationBarIconBrightness:
            Theme.of(context).brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: child,
    );
  }
}

/// Utility screen status/navigation bar overlay — delegates to
/// [SurfaceSystemOverlay] so light utility surfaces always get dark status bar
/// icons in light mode and light icons in dark mode.
class EmeraldSystemOverlay extends StatelessWidget {
  const EmeraldSystemOverlay({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => SurfaceSystemOverlay(child: child);
}

/// Shared crisp light Material 3 utility header used by secondary screens.
/// Keeps the legacy class name for seamless migration across utility routes.
class EmeraldSplitHeader extends StatelessWidget {
  const EmeraldSplitHeader({
    required this.title,
    this.subtitle,
    this.trailing,
    this.bottom,
    this.showBack = true,
    this.onBack,
    this.sheetColor,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? bottom;
  final bool showBack;
  final VoidCallback? onBack;
  final Color? sheetColor;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    final cs = context.colors;
    final canPop = showBack && Navigator.of(context).canPop();

    return ColoredBox(
      color: sheetColor ?? cs.surface,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            canPop ? Gap.sm : Gap.lg,
            Gap.xs,
            Gap.lg,
            bottom != null ? Gap.sm : Gap.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (canPop) ...[
                    EmeraldHeaderIconButton(
                      icon: AppIcons.arrowLeft,
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).backButtonTooltip,
                      onTap: onBack ?? () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: Gap.xs),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleLarge?.copyWith(
                        color: cs.onSurface,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: Gap.xs),
                    trailing!,
                  ],
                ],
              ),
              if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                Padding(
                  padding: EdgeInsets.only(
                    left: canPop ? Gap.sm : 0,
                    top: Gap.xxs,
                  ),
                  child: Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      color: sweep.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
              if (bottom != null) ...[
                Padding(
                  padding: EdgeInsets.only(
                    left: canPop ? Gap.sm : 0,
                    top: Gap.sm,
                  ),
                  child: bottom!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 48dp icon button designed for light M3 utility headers.
class EmeraldHeaderIconButton extends StatelessWidget {
  const EmeraldHeaderIconButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
    super.key,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      constraints: const BoxConstraints(
        minWidth: kMinTapTarget,
        minHeight: kMinTapTarget,
      ),
      onPressed: () {
        AppHaptics.selection();
        onTap();
      },
      icon: Icon(icon, size: 22, color: context.colors.onSurface),
    );
  }
}

/// High-contrast surface pill button/badge for [EmeraldSplitHeader.trailing].
class EmeraldHeaderPill extends StatelessWidget {
  const EmeraldHeaderPill({
    required this.label,
    this.icon,
    this.onTap,
    super.key,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: cs.primary),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelMedium?.copyWith(
              color: cs.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    return Material(
      color: cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.pill),
        side: BorderSide(color: sweep.hairline),
      ),
      child: onTap != null
          ? InkWell(
              borderRadius: BorderRadius.circular(Radii.pill),
              onTap: () {
                AppHaptics.selection();
                onTap!();
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Center(child: content),
              ),
            )
          : content,
    );
  }
}
