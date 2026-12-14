import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';

/// Adaptive Material 3 system bar chrome for light & dark surface screens.
class SurfaceSystemOverlay extends StatelessWidget {
  const SurfaceSystemOverlay({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = context.colors;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: cs.surfaceContainerLowest,
        systemNavigationBarIconBrightness: isDark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: child,
    );
  }
}

/// Clean light/dark Material 3 screen header for utility tabs and sub-screens.
///
/// Replaces heavy full-bleed dark emerald hoods with airy surface-toned chrome,
/// generous Vietnamese wrapping, and 48x48dp accessible controls.
class AppPageHeader extends StatelessWidget {
  const AppPageHeader({
    required this.title,
    this.subtitle,
    this.trailing,
    this.actions,
    this.bottom,
    this.showBack = false,
    this.onBack,
    this.showDivider = false,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget>? actions;
  final Widget? bottom;
  final bool showBack;
  final VoidCallback? onBack;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final canPop = showBack && Navigator.of(context).canPop();

    return SurfaceSystemOverlay(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: cs.surface,
          border: showDivider
              ? Border(bottom: BorderSide(color: sweep.hairline))
              : null,
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Gap.lg,
              Gap.sm,
              Gap.lg,
              Gap.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (canPop) ...[
                      AppHeaderIconButton(
                        icon: AppIcons.arrowLeft,
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).backButtonTooltip,
                        onTap: onBack ?? () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: Gap.sm),
                    ],
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          maxLines: 2,
                          style: (canPop
                                  ? context.text.titleLarge
                                  : context.text.headlineSmall)
                              ?.copyWith(
                                color: cs.onSurface,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: Gap.xs),
                      trailing!,
                    ],
                    if (actions != null && actions!.isNotEmpty) ...[
                      const SizedBox(width: Gap.xs),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < actions!.length; i++) ...[
                            if (i > 0) const SizedBox(width: Gap.xs),
                            actions![i],
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
                if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: context.text.bodySmall?.copyWith(
                      color: sweep.textSecondary,
                    ),
                  ),
                ],
                if (bottom != null) ...[
                  const SizedBox(height: Gap.sm),
                  bottom!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Accessible 48x48dp surface icon button designed for [AppPageHeader].
class AppHeaderIconButton extends StatelessWidget {
  const AppHeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.selected = false,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final bg = selected ? cs.primaryContainer : cs.surfaceContainerLowest;
    final fg = selected ? cs.primary : cs.onSurface;
    final border = selected ? cs.primary : sweep.hairline;

    return Semantics(
      button: true,
      enabled: onTap != null,
      selected: selected,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.brMd,
            side: BorderSide(color: border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap == null
                ? null
                : () {
                    AppHaptics.selection();
                    onTap!();
                  },
            child: SizedBox(
              width: kMinTapTarget,
              height: kMinTapTarget,
              child: Icon(icon, size: 20, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}
