import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_bottom_nav.dart';

/// The persistent adaptive navigation frame hosting the 5 tab branches.
/// Compact (<600dp): Material 3 [AppBottomNav].
/// Medium/Expanded (>=600dp): Material 3 [NavigationRail].
class AppShell extends StatefulWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _scrollers = <int, BuildContext>{};

  void _onTap(int index) {
    final shell = widget.navigationShell;
    if (index != shell.currentIndex) {
      shell.goBranch(index);
      return;
    }
    final ctx = _scrollers[index];
    if (ctx == null || !ctx.mounted) return;
    final position = Scrollable.maybeOf(ctx)?.position;
    if (position == null ||
        !position.hasPixels ||
        position.pixels <= position.minScrollExtent) {
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(position.minScrollExtent);
    } else {
      position.animateTo(
        position.minScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= 600;
    final l10n = context.l10n;
    final cs = context.colors;
    final sweep = context.sweep;

    final body = NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.axis == Axis.vertical &&
            n.context != null &&
            n.depth == 0) {
          _scrollers[widget.navigationShell.currentIndex] = n.context!;
        }
        return false;
      },
      child: widget.navigationShell,
    );

    if (useRail) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: widget.navigationShell.currentIndex,
              onDestinationSelected: _onTap,
              backgroundColor: cs.surfaceContainerLowest,
              indicatorColor: cs.primaryContainer,
              labelType: width >= 840
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              extended: width >= 840,
              destinations: [
                NavigationRailDestination(
                  icon: const Icon(AppIcons.home),
                  label: Text(l10n.navHome),
                ),
                NavigationRailDestination(
                  icon: const Icon(AppIcons.pantry),
                  label: Text(l10n.navPantry),
                ),
                NavigationRailDestination(
                  icon: const Icon(AppIcons.suggestions),
                  label: Text(l10n.navSuggestions),
                ),
                NavigationRailDestination(
                  icon: const Icon(AppIcons.shopping),
                  label: Text(l10n.navShopping),
                ),
                NavigationRailDestination(
                  icon: const Icon(AppIcons.profile),
                  label: Text(l10n.navProfile),
                ),
              ],
            ),
            VerticalDivider(width: 1, thickness: 1, color: sweep.hairline),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: AppBottomNav(
        currentIndex: widget.navigationShell.currentIndex,
        onTap: _onTap,
      ),
    );
  }
}
