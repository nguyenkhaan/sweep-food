import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/home_theme.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/home/presentation/widgets/home_pressable.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

/// Compact Emerald Header for Home (Personal Kitchen Pulse).
class HomeHeaderBar extends StatelessWidget {
  const HomeHeaderBar({
    required this.unread,
    required this.onQuickAdd,
    required this.onNotifications,
    this.totalItems,
    super.key,
  });

  final int unread;
  final VoidCallback onQuickAdd;
  final VoidCallback onNotifications;
  final int? totalItems;

  static String greetingLine(AppL10n l10n, int? totalItems) {
    final hour = DateTime.now().hour;
    final base = hour < 11
        ? l10n.greetingMorning
        : (hour < 14
              ? l10n.greetingNoon
              : (hour < 18 ? l10n.greetingAfternoon : l10n.greetingEvening));
    return totalItems == null ? base : '$base · Kho có $totalItems món';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final actionFill = Colors.white.withValues(alpha: 0.12);
    final sweep = context.sweep;
    final greeting = greetingLine(l10n, totalItems);

    return DecoratedBox(
      decoration: BoxDecoration(color: context.homeHero),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Gap.md,
                Gap.xs,
                Gap.md,
                Gap.md,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          greeting,
                          style: context.text.labelLarge?.copyWith(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          l10n.homeWhatToEat,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleLarge?.copyWith(
                            color: sweep.onHeroSurface,
                            fontSize: 22,
                            letterSpacing: -0.44,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Gap.xs),
                  _HeaderIconCircle(
                    icon: AppIcons.add,
                    tooltip: l10n.homeQuickAdd,
                    bg: actionFill,
                    fg: sweep.onHeroSurface,
                    border: sweep.onHeroSurface.withValues(alpha: 0.16),
                    onTap: () {
                      AppHaptics.light();
                      onQuickAdd();
                    },
                  ),
                  const SizedBox(width: Gap.xs),
                  _HeaderBellButton(
                    unread: unread,
                    tooltip: l10n.notifTitle,
                    bg: actionFill,
                    border: sweep.onHeroSurface.withValues(alpha: 0.16),
                    fg: sweep.onHeroSurface,
                    badgeBorder: sweep.heroSurfaceElevated,
                    onTap: onNotifications,
                  ),
                ],
              ),
            ),
          ),
          Container(
            height: 18,
            decoration: BoxDecoration(
              color: context.homeCanvas,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderIconCircle extends StatelessWidget {
  const _HeaderIconCircle({
    required this.icon,
    required this.tooltip,
    required this.bg,
    required this.fg,
    required this.onTap,
    this.border,
  });

  final IconData icon;
  final String tooltip;
  final Color bg;
  final Color fg;
  final Color? border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: HomePressable(
        pressedScale: 0.94,
        haptic: false,
        onTap: onTap,
        builder: (context, _) => Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: Radii.brMd,
            border: border != null ? Border.all(color: border!) : null,
          ),
          child: Icon(icon, size: 20, color: fg),
        ),
      ),
    );
  }
}

class _HeaderBellButton extends StatelessWidget {
  const _HeaderBellButton({
    required this.unread,
    required this.tooltip,
    required this.bg,
    required this.border,
    required this.fg,
    required this.badgeBorder,
    required this.onTap,
  });

  final int unread;
  final String tooltip;
  final Color bg;
  final Color border;
  final Color fg;
  final Color badgeBorder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    return Tooltip(
      message: tooltip,
      child: HomePressable(
        pressedScale: 0.94,
        onTap: onTap,
        builder: (context, _) => Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: Radii.brMd,
            border: Border.all(color: border),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(AppIcons.bell, size: 20, color: fg),
              if (unread > 0)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: sweep.ctaWarm,
                      shape: BoxShape.circle,
                      border: Border.all(color: badgeBorder, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
