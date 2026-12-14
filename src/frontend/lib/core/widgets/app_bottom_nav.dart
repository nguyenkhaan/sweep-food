import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/kitchen_micro_interactions.dart';

/// Persistent 5-tab botanical bottom navigation bar.
/// Order: Trang chủ · Kho · Gợi ý · Mua sắm · Cá nhân.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    required this.currentIndex,
    required this.onTap,
    this.notificationBadge = false,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool notificationBadge;

  static const _icons = [
    AppIcons.home,
    AppIcons.pantry,
    AppIcons.suggestions,
    AppIcons.shopping,
    AppIcons.profile,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final labels = [
      l10n.navHome,
      l10n.navPantry,
      l10n.navSuggestions,
      l10n.navShopping,
      l10n.navProfile,
    ];
    final reduced = MediaQuery.disableAnimationsOf(context);
    final duration = AppMotion.resolve(context, context.motion.fast);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.surfaceContainerLowest,
        border: Border(top: BorderSide(color: context.sweep.hairline)),
      ),
      child: NavigationBar(
        selectedIndex: currentIndex,
        animationDuration: reduced ? Duration.zero : duration,
        onDestinationSelected: (idx) {
          if (idx != currentIndex) AppHaptics.selection();
          onTap(idx);
        },
        destinations: [
          for (var i = 0; i < _icons.length; i++)
            NavigationDestination(
              icon: (i == 0 && notificationBadge)
                  ? Badge(
                      smallSize: 7,
                      backgroundColor: context.sweep.ctaWarm,
                      child: Icon(_icons[i]),
                    )
                  : Icon(_icons[i]),
              selectedIcon: SpringPopIcon(
                key: ValueKey('nav-selected-$i'),
                icon: _icons[i],
              ),
              label: labels[i],
            ),
        ],
      ),
    );
  }
}
