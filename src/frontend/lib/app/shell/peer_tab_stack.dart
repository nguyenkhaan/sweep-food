import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/home_theme.dart';

/// Branch navigators remain at stable child indices. Only visited branches mount.
class PeerTabStack extends StatefulWidget {
  const PeerTabStack({
    required this.currentIndex,
    required this.children,
    super.key,
  });
  final int currentIndex;
  final List<Widget> children;
  @override
  State<PeerTabStack> createState() => _PeerTabStackState();
}

class _PeerTabStackState extends State<PeerTabStack>
    with SingleTickerProviderStateMixin {
  late final clock = AnimationController(vsync: this, value: 1);
  late final visited = <int>{widget.currentIndex};
  int? outgoing;
  double direction = 1, startAlpha = 1, startOffset = 0;
  static const enter = Cubic(.2, 0, 0, 1);
  bool get reduced => MediaQuery.disableAnimationsOf(context);
  (double, double) pose(int i) {
    final t = clock.value;
    if (i == outgoing) {
      final p = Curves.easeInQuad.transform(
        (t / (reduced ? 0.5 : 75 / 230)).clamp(0, 1),
      );
      return (
        startAlpha * (1 - p),
        reduced ? 0 : startOffset * (1 - p) - 6 * direction * p,
      );
    }
    if (i != widget.currentIndex) return (0, 0);
    final delay = reduced ? 0.5 : 55 / 230;
    final p = enter.transform(((t - delay) / (1 - delay)).clamp(0, 1));
    return (p, reduced ? 0 : 12 * direction * (1 - p));
  }

  @override
  void didUpdateWidget(PeerTabStack old) {
    super.didUpdateWidget(old);
    if (old.currentIndex == widget.currentIndex) return;
    // Keep whichever visible layer has more ink; discard the interrupted target.
    final t = clock.value, delay = reduced ? 0.5 : 55 / 230;
    final visible = enter.transform(((t - delay) / (1 - delay)).clamp(0, 1));
    final previous = outgoing;
    if (previous != null &&
        previous != widget.currentIndex &&
        pose(previous).$1 > visible) {
      final p = pose(previous);
      startAlpha = p.$1;
      startOffset = p.$2;
    } else {
      outgoing = old.currentIndex;
      startAlpha = visible;
      startOffset = reduced ? 0 : 12 * direction * (1 - visible);
    }
    direction = widget.currentIndex > old.currentIndex ? 1 : -1;
    visited.add(widget.currentIndex);
    clock.duration = Duration(milliseconds: reduced ? 100 : 230);
    clock.forward(from: 0);
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.homeCanvas,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: MediaQuery.paddingOf(context).top + 90,
            width: double.infinity,
            child: ColoredBox(color: context.homeHero),
          ),
        ),
        for (var i = 0; i < widget.children.length; i++)
          if (visited.contains(i))
            AnimatedBuilder(
              key: ValueKey(i),
              animation: clock,
              child: TickerMode(
                enabled: i == widget.currentIndex,
                child: HeroMode(
                  enabled: i == widget.currentIndex,
                  child: RepaintBoundary(child: widget.children[i]),
                ),
              ),
              builder: (context, child) {
                final (opacity, dx) = pose(i);
                final active = i == widget.currentIndex;
                return Offstage(
                  offstage: !active && opacity == 0,
                  child: ExcludeFocus(
                    excluding: !active,
                    child: ExcludeSemantics(
                      excluding: !active,
                      child: IgnorePointer(
                        ignoring: !active,
                        child: Opacity(
                          opacity: opacity,
                          child: Transform.translate(
                            offset: Offset(dx, 0),
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
      ],
    ),
  );
}
