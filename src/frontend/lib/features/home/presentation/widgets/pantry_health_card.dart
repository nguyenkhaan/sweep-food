import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/home_theme.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_health.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';

class PantryHealthCard extends ConsumerWidget {
  const PantryHealthCard({
    required this.counts,
    required this.readyCount,
    super.key,
  });
  final Map<PantryHealth, int> counts;
  final int? readyCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void openPantry([PantryHealth? health]) {
      ref.invalidate(pantryFilterControllerProvider);
      context.go(
        health == null
            ? Routes.pantry
            : '${Routes.pantry}?health=${health.name}',
      );
    }

    final colors = [context.homeAmber, context.homeBrand, context.homeDry];
    return Container(
      decoration: context.homePanel,
      padding: Insets.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(context.l10n.homePantryTitle, style: context.homeTitle),
              ),
              TextButton(onPressed: openPantry, child: const Text('Mở kho ›')),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(Radii.pill),
            child: SizedBox(
              height: 8,
              child: Row(
                spacing: 2,
                children: [
                  for (final b in PantryHealth.values)
                    if ((counts[b] ?? 0) > 0)
                      Expanded(
                        flex: counts[b]!,
                        child: ColoredBox(
                          color: colors[b.index],
                          child: const SizedBox.expand(),
                        ),
                      ),
                ],
              ),
            ),
          ),
          Row(
            children: [
              for (final b in PantryHealth.values)
                Expanded(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                    ),
                    onPressed: () => openPantry(b),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.circle, size: 7, color: colors[b.index]),
                        const SizedBox(width: Gap.xxs),
                        Flexible(
                          child: Text(
                            '${counts[b] ?? 0} ${b.label.toLowerCase()}',
                            style: context.text.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (readyCount != null)
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                backgroundColor: context.homeTonal,
                foregroundColor: context.homeBrand,
                shape: const RoundedRectangleBorder(borderRadius: Radii.brMd),
              ),
              onPressed: () => context.go(
                readyCount == 0
                    ? Routes.suggestions
                    : '${Routes.suggestions}?filter=readyToCook',
              ),
              icon: const Icon(AppIcons.chefHat, size: 18),
              label: Text(
                readyCount == 0
                    ? 'Tìm món từ đồ sẵn có ›'
                    : 'Nấu ngay được $readyCount món từ đồ sẵn có ›',
              ),
            ),
        ],
      ),
    );
  }
}
