import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/domain/entities/user.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';
import 'package:sweepfood/shared/presentation/allergy_warning_banner.dart';

class _Session extends SessionController {
  _Session(this.allergic);
  final bool allergic;

  @override
  Future<Session?> build() async => Session(
    user: User(
      id: 'u', phone: '1', name: 'Test',
      nutritionProfile: NutritionProfile(allergies: allergic ? [AllergyGroup.sesame] : []),
    ),
    accessToken: 'a', refreshToken: 'r',
  );
}

void main() {
  for (final allergic in [true, false]) {
    testWidgets('allergy warning visibility: $allergic', (tester) async {
      final container = ProviderContainer(overrides: [
        sessionControllerProvider.overrideWith(() => _Session(allergic)),
      ]);
      addTearDown(container.dispose);
      await container.read(sessionControllerProvider.future);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('vi'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: const Scaffold(body: SingleChildScrollView(child: AllergyWarningBanner())),
        ),
      ));
      expect(find.textContaining('Kiểm tra kỹ nhãn'), allergic ? findsOneWidget : findsNothing);
      expect(find.textContaining('không bảo đảm an toàn'), allergic ? findsOneWidget : findsNothing);
    });
  }
}
