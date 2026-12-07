import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/shell/peer_tab_stack.dart';
import 'package:sweepfood/app/theme/app_theme.dart';

void main() {
  for (final reduced in [false, true]) {
    testWidgets(
      'rapid far jumps preserve lazy branch state (reduce motion: $reduced)',
      (t) async {
        final selected = ValueNotifier(0);
        addTearDown(selected.dispose);
        final builds = <int>{};
        await t.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: ValueListenableBuilder<int>(
                valueListenable: selected,
                builder: (_, i, _) => PeerTabStack(
                  currentIndex: i,
                  children: List.generate(
                    5,
                    (n) => Builder(
                      builder: (_) {
                        builds.add(n);
                        return Material(
                          child: ListView.builder(
                            itemCount: 80,
                            itemBuilder: (_, j) => Text('tab$n/$j'),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(builds, {0});
        await t.drag(find.byType(ListView), const Offset(0, -600));
        await t.pumpAndSettle();
        final offset = t
            .state<ScrollableState>(find.byType(Scrollable))
            .position
            .pixels;
        selected.value = 4;
        await t.pump();
        void expectOnlyTarget(int target) {
          expect(find.byType(ListView), findsOneWidget);
          expect(find.text('tab$target/0'), findsOneWidget);
          for (final layer in t.widgetList<Opacity>(find.ancestor(
            of: find.byType(ListView),
            matching: find.byType(Opacity),
          ))) {
            expect(layer.opacity, 1);
          }
        }
        expectOnlyTarget(4);
        for (var ms = 0; ms < 65; ms++) {
          await t.pump(const Duration(milliseconds: 1));
          expectOnlyTarget(4);
        }
        selected.value = 2;
        await t.pump();
        for (var ms = 0; ms <= 180; ms++) {
          expectOnlyTarget(2);
          await t.pump(const Duration(milliseconds: 1));
        }
        await t.pumpAndSettle();
        expect(builds, {0, 2, 4});
        expect(find.text('tab2/0'), findsOneWidget);
        selected.value = 0;
        await t.pumpAndSettle();
        expect(
          t.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
          offset,
        );
      },
    );
  }
}
