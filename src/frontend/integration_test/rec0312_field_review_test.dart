import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/dio_api_client.dart';
import 'package:sweepfood/core/network/network_providers.dart';
import 'package:sweepfood/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/meal_plan/presentation/widgets/meal_plan_proposal_sheet.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/screens/cookable_recipes_screen.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';
import 'package:sweepfood/shared/presentation/safety_diagnostic_view.dart';
import '../test/helpers/live_otp_capture.dart';

class _Authenticated extends SessionController {
  _Authenticated(this.session);
  final Session session;
  @override
  Future<Session?> build() async => session;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const url = String.fromEnvironment('LIVE_BASE_URL');
  testWidgets('one fridge: server rejects a visible stale proposal after a sesame profile change', (tester) async {
    expect({'127.0.0.1', '10.0.2.2', 'localhost'}, contains(Uri.parse(url).host));
    final otp = LiveOtpCapture();
    final dio = Dio(BaseOptions(baseUrl: url))..interceptors.add(otp);
    addTearDown(dio.close);
    final api = DioApiClient(dio);
    final auth = AuthRemoteDataSource(api);
    final suffix = DateTime.now().microsecondsSinceEpoch.toString();
    final phone = '+8493${suffix.substring(suffix.length - 7)}';
    const password = 'isolated-test-account';
    await auth.register(
      phone: phone,
      email: registrationEmail(phone),
      password: password,
    );
    await auth.verifyRegister(
      phone: phone,
      otp: await registrationCode(phone),
      password: password,
    );
    final tokens = await auth.login(phone: phone, password: password);
    dio.options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
    final user = (await auth.profile()).toEntity();
    final session = Session(user: user, accessToken: tokens.accessToken, refreshToken: tokens.refreshToken);
    final scope = ProviderContainer(overrides: [apiClientProvider.overrideWithValue(api), sessionControllerProvider.overrideWith(() => _Authenticated(session))]);
    addTearDown(scope.dispose);
    await scope.read(safetySyncControllerProvider.future);
    final now = DateTime.now();
    final fridge = [for (final name in ['Má đùi gà', 'Nấm bào ngư']) PantryItem(id: name, name: name, category: '', quantity: 50, unit: MeasurementUnit.gram, storageTier: StorageTier.fridge, addedAt: now, source: PantrySource.manual, status: PantryItemStatus.active)];
    Future<void> show(Widget page) => tester.pumpWidget(UncontrolledProviderScope(container: scope, child: MaterialApp(theme: AppTheme.light, locale: const Locale('vi'), supportedLocales: AppL10n.supportedLocales, localizationsDelegates: AppL10n.localizationsDelegates, home: Scaffold(body: page))));
    Future<void> visible(Finder finder) async {
      final deadline = DateTime.now().add(const Duration(seconds: 45));
      while (finder.evaluate().isEmpty && DateTime.now().isBefore(deadline)) { await tester.pump(const Duration(milliseconds: 150)); }
      expect(finder, findsWidgets);
    }
    await show(CookableRecipesScreen(selectedItems: fridge));
    await visible(find.byKey(const Key('cookable-recipes-results')));
    final plan = await api.post(ApiPaths.mealPlans, body: {'starts_on': '2031-01-06','ends_on': '2031-01-12'}) as Map;
    final sheet = MealPlanProposalSheet(planId: plan['id'] as String, weekStart: DateTime(2031,1,6), servings: 1);
    await show(sheet);
    final confirm = find.text('Xác nhận thực đơn');
    await visible(confirm);
    await api.patch(ApiPaths.conditionalProfile, body: {'expected_user_id': user.id, 'expected_preferences': user.rawPreferences, 'preferences': {'allergies':['sesame']}});
    final confirmResponse = <int?>[];
    dio.interceptors.add(InterceptorsWrapper(onError: (error, handler) {if (error.requestOptions.path.endsWith('/proposal-items')) confirmResponse.add(error.response?.statusCode); handler.next(error);}));
    await tester.tap(confirm);
    final until = DateTime.now().add(const Duration(seconds: 15));
    while (confirmResponse.isEmpty && DateTime.now().isBefore(until)) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(confirmResponse, [409]);
    final saved = await api.get(ApiPaths.mealPlan(plan['id'] as String)) as Map;
    expect(saved['items'], isEmpty);
    await show(CookableRecipesScreen(selectedItems: List.of(fridge)));
    await visible(find.byType(SafetyDiagnosticView));
    final alternative = find.text('Tìm món khác từ cùng tủ');
    await tester.ensureVisible(alternative);
    await tester.tap(alternative);
    await visible(find.text('Chưa tìm thấy món khác đủ điều kiện'));
    expect(find.byKey(const Key('cookable-recipes-results')), findsNothing);
    await show(sheet);
    await visible(find.byType(SafetyDiagnosticView));
    expect(confirm, findsNothing);
  }, skip: url.isEmpty);
}
