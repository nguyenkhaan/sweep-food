import 'package:dio/dio.dart';
import '../test/helpers/live_otp_capture.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/dio_api_client.dart';
import 'package:sweepfood/core/network/network_providers.dart';
import 'package:sweepfood/core/storage/prefs.dart';
import 'package:sweepfood/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/safety_sync_banner.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

// Use an isolated, seeded local FastAPI/PostgreSQL stack. This test creates
// its own account. Never sign the emulator's real user in or out.
const _url = String.fromEnvironment('LIVE_BASE_URL');

class _SignedIn extends SessionController {
  _SignedIn(this.session);
  final Session session;
  @override
  Future<Session?> build() async => session;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('encrypted offline change survives restart and resolves a live conflict',
      (tester) async {
    expect({'127.0.0.1', '10.0.2.2', 'localhost'}, contains(Uri.parse(_url).host));
    final otpCapture = LiveOtpCapture();
    final dio = Dio(BaseOptions(baseUrl: _url, connectTimeout: const Duration(seconds: 3)));
    dio.interceptors.add(otpCapture);
    addTearDown(dio.close);
    final api = DioApiClient(dio);
    final auth = AuthRemoteDataSource(api);
    final tail = DateTime.now().microsecondsSinceEpoch.toString();
    final phone = '+8493${tail.substring(tail.length - 7)}';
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
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    ProviderContainer mountProviders() => ProviderContainer(overrides: [
      apiClientProvider.overrideWithValue(api),
      sharedPreferencesProvider.overrideWithValue(prefs),
      sessionControllerProvider.overrideWith(() => _SignedIn(session)),
    ]);
    final editor = mountProviders();
    final pending = editor.read(safetySyncControllerProvider.notifier);
    try {
      await editor.read(safetySyncControllerProvider.future);
      final base = pending.captureBase();
      dio.options.baseUrl = 'http://127.0.0.1:1/api'; // unreachable transport
      final saved = await pending.submit(base, {'allergies': ['egg']});
      expect(saved, isFalse);
      expect(editor.read(safetyActionsAllowedProvider), isFalse);
    } finally {
      dio.options.baseUrl = _url;
      editor.dispose();
    }
    await api.patch(ApiPaths.conditionalProfile, body: {
      'expected_user_id': user.id,
      'expected_preferences': user.rawPreferences,
      'preferences': {'allergies': ['peanut']},
    });
    final restored = mountProviders();
    addTearDown(restored.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: restored, child: MaterialApp(
      theme: AppTheme.light,
      locale: const Locale('vi'),
      supportedLocales: AppL10n.supportedLocales,
      localizationsDelegates: AppL10n.localizationsDelegates,
      home: const Scaffold(body: SafetySyncBanner()),
    )));
    final restoredStatus = await restored.read(safetySyncControllerProvider.future);
    expect(restored.read(safetyActionsAllowedProvider), isFalse);
    if (restoredStatus == SafetySyncStatus.pending) {
      await restored.read(safetySyncControllerProvider.notifier).retry();
    }
    await tester.pumpAndSettle();
    final l10n = AppL10n.of(tester.element(find.byType(SafetySyncBanner)));
    await tester.tap(find.text(l10n.safetySyncReview));
    await tester.pumpAndSettle();
    expect(find.textContaining(l10n.allergyPeanut), findsOneWidget);
    expect(find.textContaining(l10n.allergyEgg), findsOneWidget);
    await tester.tap(find.text(l10n.safetySyncUseServer));
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (!restored.read(safetyActionsAllowedProvider) && DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(restored.read(safetyActionsAllowedProvider), isTrue);
    expect((await auth.profile()).preferences['allergies'], ['peanut']);
    expect(restored.read(sessionControllerProvider).requireValue!.user.rawPreferences['allergies'], ['peanut']);
    expect(find.text(l10n.safetySyncConflict), findsNothing);
  }, skip: _url.isEmpty);
}
