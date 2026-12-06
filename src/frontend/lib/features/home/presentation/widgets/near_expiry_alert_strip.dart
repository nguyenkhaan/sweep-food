import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_colors.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/home/presentation/widgets/home_pressable.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';

/// 1-line Smart Near-Expiry Alert Strip: hidden when `items.isEmpty`,
/// shows top 1–2 urgent names + 1-tap "Cứu ngay" CTA.
class NearExpiryAlertStrip extends StatefulWidget {
  const NearExpiryAlertStrip({
    required this.items,
    required this.onRescueTap,
    super.key,
  });

  final List<PantryItem> items;
  final VoidCallback onRescueTap;

  @override
  State<NearExpiryAlertStrip> createState() => _NearExpiryAlertStripState();
}

class _NearExpiryAlertStripState extends State<NearExpiryAlertStrip>
    with SingleTickerProviderStateMixin {
  AnimationController? _pulse;

  bool get _isCriticalToday {
    if (widget.items.isEmpty) return false;
    final minDays = widget.items
        .map((e) => e.daysUntilExpiry ?? 99)
        .reduce((a, b) => a < b ? a : b);
    return minDays <= 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shouldPulse =
        _isCriticalToday && !MediaQuery.disableAnimationsOf(context);
    if (shouldPulse && _pulse == null) {
      _pulse = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2400),
      )..repeat(reverse: true);
    } else if (!shouldPulse && _pulse != null) {
      _pulse!.dispose();
      _pulse = null;
    }
  }

  @override
  void dispose() {
    _pulse?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();

    final sweep = context.sweep;
    final level = _isCriticalToday ? ExpiryLevel.critical : ExpiryLevel.soon;
    final exp = sweep.expiry(level);

    final topNames = widget.items.take(2).map((e) => e.name).join(', ');
    final extra = widget.items.length > 2
        ? ' (+${widget.items.length - 2})'
        : '';

    return HomePressable(
      onTap: widget.onRescueTap,
      builder: (context, pressed) => Container(
        padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: 10),
        decoration: BoxDecoration(
          color: exp.bg,
          borderRadius: Radii.brLg,
          border: Border.all(color: exp.fg.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            _BreathingDot(color: exp.fg, animation: _pulse),
            const SizedBox(width: Gap.xs + 2),
            Expanded(
              child: Text(
                '$topNames$extra sắp hết hạn',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelMedium?.copyWith(
                  color: exp.fg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: Gap.xs),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Gap.sm,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: exp.fg,
                borderRadius: BorderRadius.circular(Radii.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Cứu ngay',
                    style: context.text.labelSmall?.copyWith(
                      letterSpacing: 0,
                      color: context.colors.onPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 3),
                  TrailingIconNudge(
                    pressed: pressed,
                    icon: AppIcons.arrowRight,
                    size: 13,
                    color: context.colors.onPrimary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BreathingDot extends StatelessWidget {
  const _BreathingDot({required this.color, this.animation});

  final Color color;
  final Animation<double>? animation;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
    if (animation == null) return dot;
    return FadeTransition(
      opacity: Tween<double>(begin: 0.55, end: 1.0).animate(animation!),
      child: dot,
    );
  }
}
