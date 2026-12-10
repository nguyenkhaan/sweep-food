import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/domain/entities/user.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/auth/presentation/widgets/kitchen_avatar.dart';
import 'package:sweepfood/features/settings/presentation/screens/edit_profile_screen.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

class _Session extends SessionController {
  _Session(this.user);
  final User user;

  @override
  Future<Session?> build() async => Session(user: user, accessToken: 'a', refreshToken: 'r');
}

void main() {
  testWidgets('uses only the current account avatar and falls back to initials', (tester) async {
    final jpeg = base64Encode(image.encodeJpg(image.Image(width: 2, height: 2)));
    final first = ProviderContainer(overrides: [
      sessionControllerProvider.overrideWith(() => _Session(User(
        id: 'one', phone: '1', name: 'An', rawPreferences: {'avatar_jpeg_base64': jpeg},
      ))),
    ]);
    addTearDown(first.dispose);
    await first.read(sessionControllerProvider.future);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: first,
      child: const MaterialApp(home: Scaffold(body: KitchenAvatar(name: 'An', size: 72))),
    ));
    expect(tester.widget<CircleAvatar>(find.byType(CircleAvatar)).foregroundImage, isA<MemoryImage>());

    final second = ProviderContainer(overrides: [
      sessionControllerProvider.overrideWith(() => _Session(const User(id: 'two', phone: '2', name: 'Binh'))),
    ]);
    addTearDown(second.dispose);
    await second.read(sessionControllerProvider.future);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: second,
      child: const MaterialApp(home: Scaffold(body: KitchenAvatar(name: 'Binh', size: 72))),
    ));
    expect(tester.widget<CircleAvatar>(find.byType(CircleAvatar)).foregroundImage, isNull);
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('profile editor exposes the photo picker', (tester) async {
    final container = ProviderContainer(overrides: [
      sessionControllerProvider.overrideWith(() => _Session(const User(id: 'one', phone: '1', name: 'An'))),
    ]);
    addTearDown(container.dispose);
    await container.read(sessionControllerProvider.future);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        locale: Locale('en'),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: EditProfileScreen(),
      ),
    ));
    expect(find.text('Choose profile photo'), findsOneWidget);
  });
}
