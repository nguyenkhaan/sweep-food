import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/home_theme.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/formatters/ingredient_name.dart';
import 'package:sweepfood/features/home/presentation/widgets/home_pressable.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';

class NearExpiryAlertStrip extends StatelessWidget {
  const NearExpiryAlertStrip({
    required this.items,
    required this.onRescueTap,
    super.key,
  });

  final List<PantryItem> items;
  final VoidCallback onRescueTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final labels = items.map((i) => formatIngredientName(i.name)).toSet();
    final topNames = labels.take(2).join(', ');
    final extra = labels.length > 2 ? ' · +${labels.length - 2} món' : '';

    return HomePressable(
      onTap: onRescueTap,
      builder: (context, pressed) => Container(
        padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: 10),
        decoration: BoxDecoration(
          color: context.homeAmberBg,
          borderRadius: Radii.brLg,
          border: Border.all(color: context.homeAmberLine),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${items.length} món đến hạn trong 2 ngày',
                    style: context.text.labelLarge?.copyWith(
                      color: context.homeAmber,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '$topNames$extra',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      color: context.homeAmber,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Gap.xs),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Gap.sm,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: context.homeAmber,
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
