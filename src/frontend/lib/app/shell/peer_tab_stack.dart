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
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    value: 1,
  );
  late final visited = <int>{widget.currentIndex};
  double entryOffset = 0;
  static const enter = Cubic(.2, 0, 0, 1);

  @override
  void didUpdateWidget(PeerTabStack old) {
    super.didUpdateWidget(old);
    if (old.currentIndex == widget.currentIndex) return;
    entryOffset = widget.currentIndex > old.currentIndex ? 8 : -8;
    visited.add(widget.currentIndex);
    if (MediaQuery.disableAnimationsOf(context)) {
      clock.value = 1;
    } else {
      clock.forward(from: 0);
    }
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
            Offstage(
              key: ValueKey(i),
              offstage: i != widget.currentIndex,
              child: ExcludeFocus(
                excluding: i != widget.currentIndex,
                child: TickerMode(
                  enabled: i == widget.currentIndex,
                  child: HeroMode(
                    enabled: i == widget.currentIndex,
                    child: AnimatedBuilder(
                      animation: i == widget.currentIndex ? clock : kAlwaysCompleteAnimation,
                      builder: (context, child) => Transform.translate(
                        offset: Offset(
                          MediaQuery.disableAnimationsOf(context)
                              ? 0
                              : entryOffset * (1 - enter.transform(clock.value)),
                          0,
                        ),
                        child: child,
                      ),
                      child: RepaintBoundary(child: widget.children[i]),
                    ),
                  ),
                ),
              ),
            ),
      ],
    ),
  );
}
