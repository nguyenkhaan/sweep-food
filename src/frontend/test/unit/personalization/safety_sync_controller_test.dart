import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/core/error/app_exception.dart';
import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/network_providers.dart';
import 'package:sweepfood/core/storage/storage_providers.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/domain/entities/user.dart';
import 'package:sweepfood/features/auth/domain/repositories/auth_repository.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';

class _Storage extends Mock implements FlutterSecureStorage {}
class _Api extends Mock implements ApiClient {}
class _Auth extends Mock implements AuthRepository {}
class _Session extends SessionController {
  @override
  Future<Session?> build() async => _session('a');
  void switchTo(String id) => state = AsyncData(_session(id));
  @override
  void applyUpdatedUser(User user) {
    final current = state.asData?.value;
    if (current?.user.id == user.id) state = AsyncData(current!.copyWith(user: user));
  }
}
Session _session(String id) => Session(user: User(id: id, phone: '1'), accessToken: 'x', refreshToken: 'y');
Map<String, dynamic> _profile(String id, Map<String, dynamic> prefs) =>
    {'user_id': id, 'phone': '1', 'preferences': prefs};

void main() {
  setUpAll(() => registerFallbackValue(const AndroidOptions()));

  late _Storage storage;
  late _Api api;
  late _Auth auth;
  late _Session session;
  late Map<String, String> disk;
  late ProviderContainer container;
  late ProviderSubscription<AsyncValue<SafetySyncStatus>> subscription;

  setUp(() async {
    storage = _Storage(); api = _Api(); auth = _Auth(); session = _Session(); disk = {};
    when(() => storage.read(key: any(named: 'key'), aOptions: any(named: 'aOptions')))
        .thenAnswer((i) async => disk[i.namedArguments[#key]]);
    when(() => storage.write(key: any(named: 'key'), value: any(named: 'value'), aOptions: any(named: 'aOptions')))
        .thenAnswer((i) async { disk[i.namedArguments[#key] as String] = i.namedArguments[#value] as String; });
    when(() => storage.delete(key: any(named: 'key'), aOptions: any(named: 'aOptions')))
        .thenAnswer((i) async { disk.remove(i.namedArguments[#key]); });
    container = ProviderContainer(overrides: [
      flutterSecureStorageProvider.overrideWith((ref) => storage),
      apiClientProvider.overrideWith((ref) => api),
      authRepositoryProvider.overrideWith((ref) => auth),
      sessionControllerProvider.overrideWith(() => session),
    ]);
    subscription = container.listen(safetySyncControllerProvider, (_, _) {});
    await container.read(safetySyncControllerProvider.future);
  });
  tearDown(() { subscription.close(); container.dispose(); });

  test('empty edit does not submit when there is no pending draft', () async {
    final sync = container.read(safetySyncControllerProvider.notifier);
    expect(await sync.submit(sync.captureBase(), {}), isTrue);
    expect(disk, isEmpty);
    verifyNever(() => api.patch(any(), body: any(named: 'body')));
  });

  test('empty edit does not acknowledge an existing draft', () async {
    disk['safety.sync.v1.a'] = jsonEncode({
      'owner': 'a', 'base': {}, 'patch': {'diet': 'vegan'},
    });
    final sync = container.read(safetySyncControllerProvider.notifier);
    expect(await sync.submit(sync.captureBase(), {}), isFalse);
    expect(container.read(safetySyncControllerProvider).value, SafetySyncStatus.pending);
    expect(disk['safety.sync.v1.a'], isNotNull);
    verifyNever(() => api.patch(any(), body: any(named: 'body')));
  });

  test('offline submission is durable and retry acknowledges it', () async {
    when(() => api.patch(any(), body: any(named: 'body')))
        .thenThrow(const AppException('offline'));
    final sync = container.read(safetySyncControllerProvider.notifier);
    expect(await sync.submit(sync.captureBase(), {'diet': 'vegan'}), isFalse);
    expect(disk['safety.sync.v1.a'], isNotNull);
    expect(container.read(safetySyncControllerProvider).value, SafetySyncStatus.pending);
    when(() => api.patch(any(), body: any(named: 'body')))
        .thenAnswer((_) async => _profile('a', {'diet': 'vegan'}));
    await sync.retry();
    expect(disk, isEmpty);
    expect(container.read(safetySyncControllerProvider).value, SafetySyncStatus.clear);
  });

  test('account switch during request cannot acknowledge another owner', () async {
    final response = Completer<dynamic>();
    when(() => api.patch(any(), body: any(named: 'body'))).thenAnswer((_) => response.future);
    disk['safety.sync.v1.b'] = jsonEncode({'owner': 'b', 'base': {}, 'patch': {'diet': 'vegan'}});
    final sync = container.read(safetySyncControllerProvider.notifier);
    final saving = sync.submit(sync.captureBase(), {'diet': 'balanced'});
    await untilCalled(() => api.patch(any(), body: any(named: 'body')));
    session.switchTo('b');
    response.complete(_profile('a', {'diet': 'balanced'}));
    expect(await saving, isFalse);
    await sync.retry();
    expect(disk['safety.sync.v1.a'], isNotNull);
    expect(disk['safety.sync.v1.b'], isNotNull);
    expect(container.read(safetySyncControllerProvider).value, SafetySyncStatus.pending);
  });

  test('storage write failure remains fail closed', () async {
    when(() => storage.write(key: any(named: 'key'), value: any(named: 'value'), aOptions: any(named: 'aOptions')))
        .thenThrow(StateError('disk failed'));
    final sync = container.read(safetySyncControllerProvider.notifier);
    await expectLater(sync.submit(sync.captureBase(), {'diet': 'vegan'}), throwsStateError);
    expect(container.read(safetySyncControllerProvider).hasError, isTrue);
    verifyNever(() => api.patch(any(), body: any(named: 'body')));
  });

  test('keep local uses reviewed base and conflicts again after third writer', () async {
    var attempts = 0;
    when(() => api.patch(any(), body: any(named: 'body'))).thenAnswer((i) async {
      attempts++;
      if (attempts == 2) {
        final body = i.namedArguments[#body] as Map;
        expect(body['expected_preferences'], {'diet': 'vegetarian'});
      }
      throw const AppException('conflict', statusCode: 409);
    });
    var refresh = 0;
    when(() => auth.me()).thenAnswer((_) async {
      refresh++;
      return Right(User(id: 'a', phone: '1', rawPreferences: {'diet': refresh == 1 ? 'vegetarian' : 'balanced'}));
    });
    final sync = container.read(safetySyncControllerProvider.notifier);
    expect(await sync.submit(sync.captureBase(), {'diet': 'vegan'}), isFalse);
    expect(sync.conflict?.serverPreferences['diet'], 'vegetarian');
    await sync.keepLocal();
    expect(container.read(safetySyncControllerProvider).value, SafetySyncStatus.conflict);
    expect(sync.conflict?.serverPreferences['diet'], 'balanced');
    expect(disk['safety.sync.v1.a'], isNotNull);
  });
}
