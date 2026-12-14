import 'dart:async';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sweepfood/core/error/error_mapper.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/network_providers.dart';
import 'package:sweepfood/core/storage/storage_providers.dart';
import 'package:sweepfood/features/auth/data/models/auth_dto.dart';
import 'package:sweepfood/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

Map<String, dynamic> _copy(Map<String, dynamic> value) =>
    Map<String, dynamic>.from(jsonDecode(jsonEncode(value)) as Map);

dynamic _freeze(dynamic value) {
  if (value is Map) {
    return Map<String, dynamic>.unmodifiable(
      value.map((key, item) => MapEntry(key as String, _freeze(item))),
    );
  }
  if (value is List) return List<dynamic>.unmodifiable(value.map(_freeze));
  return value;
}

class SafetyEditBase {
  SafetyEditBase(this.owner, Map<String, dynamic> preferences)
      : preferences = _freeze(_copy(preferences)) as Map<String, dynamic>;
  final String owner;
  final Map<String, dynamic> preferences;
}

Map<String, dynamic> changedNutritionPreferences(
    SafetyEditBase base, NutritionProfile profile) {
  final before = NutritionProfile.fromPreferencesMap(base.preferences).toPreferencesMap();
  final after = profile.toPreferencesMap();
  const equality = DeepCollectionEquality();
  return {
    for (final entry in after.entries)
      if (!equality.equals(before[entry.key], entry.value)) entry.key: entry.value,
  };
}

class SafetySyncConflict {
  SafetySyncConflict(Map<String, dynamic> server, Map<String, dynamic> local)
      : serverPreferences = _freeze(_copy(server)) as Map<String, dynamic>,
        localPreferences = _freeze(_copy(local)) as Map<String, dynamic>;
  final Map<String, dynamic> serverPreferences;
  final Map<String, dynamic> localPreferences;
}

enum SafetySyncStatus { clear, pending, conflict }

final safetySyncControllerProvider =
    AsyncNotifierProvider<SafetySyncController, SafetySyncStatus>(SafetySyncController.new);

class SafetySyncController extends AsyncNotifier<SafetySyncStatus> {
  static const _storageOptions = AndroidOptions(encryptedSharedPreferences: true);
  Future<void> _tail = Future.value();
  Map<String, dynamic>? _entry;
  SafetySyncConflict? _conflict;
  String? _loadedOwner;
  SafetySyncConflict? get conflict => _conflict;
  String? get _owner => ref.read(sessionControllerProvider).asData?.value?.user.id;
  String _key(String owner) => 'safety.sync.v1.$owner';

  SafetyEditBase? captureBase() {
    final user = ref.read(sessionControllerProvider).asData?.value?.user;
    return user == null ? null : SafetyEditBase(user.id, user.rawPreferences);
  }

  @override
  Future<SafetySyncStatus> build() async {
    ref.listen(sessionControllerProvider, (previous, next) {
      if ((previous?.asData == null) != (next.asData == null) ||
          previous?.asData?.value?.user.id != next.asData?.value?.user.id) {
        if (ref.mounted) state = const AsyncLoading();
        unawaited(_serialized(() => _load()).catchError((Object error, StackTrace stack) {
          if (ref.mounted) state = AsyncError(error, stack);
        }));
      }
    });
    await ref.read(sessionControllerProvider.future);
    await _serialized(() => _load(publish: false));
    if (ref.read(sessionControllerProvider).asData == null || _loadedOwner != _owner) {
      throw StateError('Session changed while loading safety sync');
    }
    return _status();
  }

  Future<T> _serialized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _tail = _tail.then((_) async {
      try { completer.complete(await action()); } catch (e, st) { completer.completeError(e, st); }
    });
    return completer.future;
  }

  SafetySyncStatus _status() => _entry == null ? SafetySyncStatus.clear :
      (_conflict == null ? SafetySyncStatus.pending : SafetySyncStatus.conflict);
  void _publish() {
    if (ref.mounted && ref.read(sessionControllerProvider).asData != null &&
        _loadedOwner == _owner) state = AsyncData(_status());
  }

  SafetySyncConflict _review(Map<String, dynamic> entry, Map<String, dynamic> server) {
    final patch = Map<String, dynamic>.from(entry['patch'] as Map);
    final local = {...server, ...patch};
    final keys = <String>{...patch.keys, 'diet', 'dietary_preference',
      'health_conditions', 'allergies', 'disliked_ingredients'};
    Map<String, dynamic> select(Map<String, dynamic> source) => {
      for (final key in keys) if (source.containsKey(key)) key: source[key],
    };
    return SafetySyncConflict(select(server), select(local));
  }

  Future<void> _load({bool publish = true}) async {
    final owner = _owner;
    _entry = null;
    _loadedOwner = null;
    _conflict = null;
    if (owner != null) {
      final raw = await ref.read(flutterSecureStorageProvider).read(
        key: _key(owner), aOptions: _storageOptions,
      );
      if (_owner != owner) return;
      if (raw != null) {
        _entry = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        final server = _entry!['conflict_server'];
        if (server is Map) {
          _conflict = _review(_entry!, Map<String, dynamic>.from(server));
        }
      }
      _loadedOwner = owner;
    }
    if (owner == null && _owner == null) _loadedOwner = null;
    if (publish) _publish();
  }

  Future<void> _persist(String owner) => ref.read(flutterSecureStorageProvider).write(
        key: _key(owner), value: jsonEncode(_entry), aOptions: _storageOptions);

  Future<bool> submit(SafetyEditBase? base, Map<String, dynamic> patch) {
    final quietKitchenEdit =
        patch.isNotEmpty &&
        patch.keys.every((key) => key == 'household_size') &&
        state.asData?.value == SafetySyncStatus.clear;
    if (!quietKitchenEdit && ref.mounted) state = const AsyncLoading();
    return _serialized(() async {
    if (base == null || _owner != base.owner) { await _load(); return false; }
    await _load(publish: false);
    if (_owner != base.owner || _loadedOwner != base.owner || _entry != null) {
      _publish();
      return false;
    }
    if (patch.isEmpty) {
      _publish();
      return true;
    }
    _entry = {'owner': base.owner, 'base': _copy(base.preferences), 'patch': _copy(patch)};
    try { await _persist(base.owner); } catch (_) { _entry = null; rethrow; }
    if (!quietKitchenEdit) _publish();
    return _attempt();
    }).catchError((Object error, StackTrace stack) {
      if (ref.mounted) state = AsyncError(error, stack);
      throw error;
    });
  }

  Future<bool> _attempt() async {
    final entry = _entry;
    if (entry == null || _conflict != null) return false;
    final owner = entry['owner'] as String;
    if (_owner != owner) return false;
    try {
      final json = await ref.read(apiClientProvider).patch(ApiPaths.conditionalProfile, body: {
        'expected_user_id': owner,
        'expected_preferences': entry['base'],
        'preferences': entry['patch'],
      });
      final user = UserProfileDto.fromJson(Map<String, dynamic>.from(json as Map)).toEntity();
      if (_owner != owner || user.id != owner) return false;
      ref.read(sessionControllerProvider.notifier).applyUpdatedUser(user);
      try {
        await ref.read(flutterSecureStorageProvider).delete(
          key: _key(owner), aOptions: _storageOptions,
        );
      } catch (error, stack) {
        if (ref.mounted && _owner == owner) state = AsyncError(error, stack);
        return false;
      }
      _entry = null;
      _conflict = null;
      _publish();
      return true;
    } catch (error, stack) {
      if (mapError(error, stack) is ConflictFailure && _owner == owner) {
        final result = await ref.read(authRepositoryProvider).me();
        await result.fold((_) async {}, (user) async {
          if (_owner != owner || user.id != owner) return;
          final server = _copy(user.rawPreferences);
          entry['conflict_server'] = server;
          await _persist(owner);
          _conflict = _review(entry, server);
          _publish();
        });
      } else {
        _publish();
      }
      return false;
    }
  }

  Future<void> retry() {
    if (ref.mounted) state = const AsyncLoading();
    return _serialized(() async {
      await _load(publish: false);
      await _attempt();
      if (!state.hasError) _publish();
    })
        .catchError((Object error, StackTrace stack) {
      if (ref.mounted) state = AsyncError(error, stack);
      throw error;
    });
  }

  Future<void> useServer() => _serialized(() async {
    final entry = _entry;
    if (entry == null) return;
    final owner = entry['owner'] as String;
    if (_owner != owner) return;
    final result = await ref.read(authRepositoryProvider).me();
    await result.fold((failure) async { throw failure; }, (user) async {
      if (_owner != owner || user.id != owner) return;
      ref.read(sessionControllerProvider.notifier).applyUpdatedUser(user);
      await ref.read(flutterSecureStorageProvider).delete(
        key: _key(owner), aOptions: _storageOptions,
      );
      _entry = null; _conflict = null; _publish();
    });
  });

  Future<void> keepLocal() => _serialized(() async {
    final entry = _entry;
    final reviewed = _conflict;
    if (entry == null || reviewed == null || _owner != entry['owner']) return;
    final previous = _entry!;
    _entry = {...previous, 'base': _copy(Map<String, dynamic>.from(previous['conflict_server'] as Map))}
      ..remove('conflict_server');
    try {
      await _persist(previous['owner'] as String);
    } catch (_) {
      _entry = previous;
      rethrow;
    }
    _conflict = null; _publish();
    await _attempt();
  });
}
