import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/core/widgets/app_bottom_nav.dart';

/// The persistent bottom-navigation frame hosting the 5 tab branches.
/// Tab order (plan.md §4): Trang chủ · Kho · Gợi ý · Mua sắm · Cá nhân.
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
    return Scaffold(
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.axis == Axis.vertical &&
              n.context != null &&
              n.depth == 0) {
            _scrollers[widget.navigationShell.currentIndex] = n.context!;
          }
          return false;
        },
        child: widget.navigationShell,
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: widget.navigationShell.currentIndex,
        onTap: _onTap,
      ),
    );
  }
}
