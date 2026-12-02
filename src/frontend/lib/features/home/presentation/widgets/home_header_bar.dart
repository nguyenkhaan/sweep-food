import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_logo.dart';
import 'package:sweepfood/features/home/presentation/widgets/home_pressable.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

/// Compact Emerald Header for Home (Personal Kitchen Pulse).
class HomeHeaderBar extends StatelessWidget {
  const HomeHeaderBar({
    required this.unread,
    required this.onQuickAdd,
    required this.onNotifications,
    this.userName,
    super.key,
  });

  final int unread;
  final VoidCallback onQuickAdd;
  final VoidCallback onNotifications;
  final String? userName;

  static String greetingLine(AppL10n l10n, String? userName) {
    final hour = DateTime.now().hour;
    final base = hour < 11
        ? l10n.greetingMorning
        : (hour < 14
              ? l10n.greetingNoon
              : (hour < 18 ? l10n.greetingAfternoon : l10n.greetingEvening));
    final trimmed = userName?.trim() ?? '';
    return trimmed.isEmpty ? base : '$base, $trimmed';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = context.colors;
    final sweep = context.sweep;
    final greeting = greetingLine(l10n, userName);

    return DecoratedBox(
      decoration: BoxDecoration(color: sweep.heroSurface),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Gap.lg,
                Gap.xs,
                Gap.lg,
                Gap.md,
              ),
              child: Row(
                children: [
                  const AppLogo(size: 30),
                  const SizedBox(width: Gap.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          greeting,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.labelLarge?.copyWith(
                            color: sweep.onHeroMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          l10n.homeWhatToEat,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleLarge?.copyWith(
                            color: sweep.onHeroSurface,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Gap.xs),
                  _HeaderIconCircle(
                    icon: AppIcons.add,
                    tooltip: l10n.homeQuickAdd,
                    bg: sweep.heroSurfaceElevated,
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
                    bg: sweep.heroSurfaceElevated,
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
              color: cs.surface,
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
