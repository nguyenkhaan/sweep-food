import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/safety_sync_banner.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

class _Sync extends SafetySyncController {
  final comparison = SafetySyncConflict({'diet': 'vegan', 'allergies': null}, {'diet': 'vegetarian'});
  int retries = 0;
  int serverChoices = 0;
  int deviceChoices = 0;
  @override
  SafetySyncConflict? get conflict => comparison;
  @override
  Future<SafetySyncStatus> build() async => SafetySyncStatus.pending;
  @override
  Future<void> retry() async {
    retries++;
    state = const AsyncData(SafetySyncStatus.conflict);
  }
  @override
  Future<void> useServer() async {
    serverChoices++;
    state = const AsyncData(SafetySyncStatus.clear);
  }
  @override
  Future<void> keepLocal() async {
    deviceChoices++;
    state = const AsyncData(SafetySyncStatus.clear);
  }
}

void main() {
  testWidgets('retry and review show both actual values before choosing server', (tester) async {
    final sync = _Sync();
    await tester.pumpWidget(ProviderScope(
      overrides: [safetySyncControllerProvider.overrideWith(() => sync)],
      child: const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(body: SafetySyncBanner()),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('not confirmed'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(sync.retries, 1);
    expect(find.text('Use server values'), findsNothing);
    await tester.tap(find.text('Review differences'));
    await tester.pumpAndSettle();
    expect(find.text('Server: vegan'), findsOneWidget);
    expect(find.text('This device: Vegetarian'), findsOneWidget);
    expect(find.text('Server: (null)'), findsOneWidget);
    expect(find.text('This device: (not set)'), findsOneWidget);
    await tester.ensureVisible(find.text('Use server values'));
    await tester.tap(find.text('Use server values'));
    await tester.pumpAndSettle();
    expect(sync.serverChoices, 1);
    expect(sync.deviceChoices, 0);
    expect(find.text('Review differences'), findsNothing);
  });

  testWidgets('device choice is explicit', (tester) async {
    final sync = _Sync();
    await tester.pumpWidget(ProviderScope(
      overrides: [safetySyncControllerProvider.overrideWith(() => sync)],
      child: const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(body: SafetySyncBanner()),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review differences'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Keep device values'));
    await tester.tap(find.text('Keep device values'));
    await tester.pumpAndSettle();
    expect(sync.deviceChoices, 1);
    expect(sync.serverChoices, 0);
  });
}
