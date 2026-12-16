import 'package:sweepfood/core/error/failure.dart';
import 'dart:async';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:sweepfood/core/config/app_constants.dart';
import 'package:sweepfood/core/error/app_exception.dart';
import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/utils/logger.dart';
import 'package:sweepfood/features/dishes/domain/entities/local_dishes.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/cart_target.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

/// [ApiClient] that serves canned JSON from `assets/mock/*.json` with a small
/// artificial delay. Used when `AppConfig.backend == Backend.mock`.
///
/// - **GET** → returns the mapped fixture.
/// - **POST/PUT/PATCH** → echoes the request body back, adding an `id` if absent
///   (enough for optimistic-UI round trips in the mock).
/// - **DELETE** → returns `null`.
/// - Unmapped GET paths throw [MockFixtureException].
///
/// Fixture files are fleshed out per milestone (M1+). Add new mappings to
/// [_fixtures] as endpoints come online.
class MockApiClient implements ApiClient {
  MockApiClient({Duration? latency})
    : _latency = latency ?? AppConstants.mockLatency;

  final Duration _latency;
  final _cache = <String, dynamic>{};
  var _autoId = 1000;
  final Map<String, dynamic> _mockProfile = {
    'user_id': 'mock-user-1',
    'phone': '+84901234567',
    'name': 'Huy',
    'preferences': <String, dynamic>{},
  };

  /// Path prefix → fixture asset (without `assets/mock/` or `.json`).
  ///
  /// NOTE: `/auth/*` and `/users/*` are intentionally absent — auth now runs
  /// against the real backend only. Use `config/live.json` (`BACKEND=live`)
  /// to exercise the sign-in flow.
  static final Map<String, String> _fixtures = {
    ApiPaths.ingredients: 'ingredients',
    ApiPaths.inventoryBatches: 'inventory_batches',
    ApiPaths.recommendations: 'recommendations',
    '/recipes/': 'recipe',
    ApiPaths.notifications: 'notifications',
    ApiPaths.subscription: 'subscription',
    ApiPaths.reportsWasteReduction: 'waste_reduction_report',
    ApiPaths.favoriteRecipes: 'favorite_recipes',
    ApiPaths.favoriteMenus: 'favorite_menus',
    // M4 multimodal ingestion / Section G Extractions — `postMultipart` returns these canned ScanJobs.
    ApiPaths.extractionOcrLabel: 'scan_label',
    ApiPaths.extractionOcrInvoice: 'scan_receipt',
    ApiPaths.extractionAsr: 'scan_voice',
  };

  /// Read-shaped POST endpoints that return a canned fixture instead of echoing
  /// the request body (dish scoring). Matched exact-or-prefix.
  static final Map<String, String> _postFixtures = {
    ApiPaths.recommendations: 'recommendations',
  };

  String? _postFixtureKey(String path) {
    for (final e in _postFixtures.entries) {
      if (path == e.key || path.startsWith(e.key)) return e.value;
    }
    return null;
  }

  Future<dynamic> _load(String path) {
    final entry = _fixtures.entries.firstWhere(
      (e) => path == e.key || path.startsWith(e.key),
      orElse: () => throw MockFixtureException('Không có fixture cho "$path"'),
    );
    return _loadKey(entry.value);
  }

  Future<dynamic> _loadKey(String key) async {
    if (_cache.containsKey(key)) return _cache[key];
    try {
      final raw = _fillDates(
        await rootBundle.loadString('assets/mock/$key.json'),
      );
      final decoded = jsonDecode(raw);
      _cache[key] = decoded;
      return decoded;
    } catch (e) {
      throw MockFixtureException('Fixture "assets/mock/$key.json" lỗi: $e');
    }
  }

  dynamic _clone(dynamic v) => jsonDecode(jsonEncode(v));

  /// Replaces `{{today}}` / `{{today+N}}` / `{{today-N}}` — optionally with a
  /// `THH:MM` suffix (`{{today-1T19:00}}`) — with an ISO datetime so fixtures
  /// stay demo-stable regardless of run date.
  static final _dateToken = RegExp(
    r'\{\{today([+-]\d+)?(?:T(\d{2}):(\d{2}))?\}\}',
  );
  String _fillDates(String raw) {
    final today = DateTime.now();
    return raw.replaceAllMapped(_dateToken, (m) {
      final offset = int.tryParse(m.group(1) ?? '0') ?? 0;
      final hh = int.tryParse(m.group(2) ?? '0') ?? 0;
      final mm = int.tryParse(m.group(3) ?? '0') ?? 0;
      final d = DateTime(today.year, today.month, today.day + offset, hh, mm);
      return d.toIso8601String();
    });
  }

  /// FreshCheck result in the real backend shape; spoiled answers hard-stop.
  Map<String, dynamic> _mockFreshnessResult(Map<String, dynamic> body) {
    final answers = (body['answers'] as Map?)?.values.map((v) => '$v') ?? [];
    final spoiled = answers.any((a) => a == 'rotten' || a == 'slimy');
    final now = DateTime.now().toUtc();
    return {
      'kb_version': '0.3.0',
      'freshcheck_ingredient_id': 'fc_mock',
      'archetype_id': 'leafy_greens',
      'blocked': spoiled,
      'tier': spoiled ? 'tier_4_spoiled' : 'tier_1_fresh',
      'score': spoiled ? 0.0 : 9.0,
      'remaining_hours_min': spoiled ? null : 72.0,
      'remaining_hours_max': spoiled ? null : 120.0,
      'remaining_days_min': spoiled ? null : 3,
      'remaining_days_max': spoiled ? null : 5,
      'reason_code': spoiled ? 'HARD_STOP' : null,
      'reasons_vi': spoiled ? ['Có dấu hiệu hỏng'] : <String>[],
      'storage_tips_vi': ['Bảo quản trong hộp kín ở ngăn mát.'],
      'claims': <String>[],
      'rule_version': 'mock',
      'expires_at': (spoiled ? now : now.add(const Duration(days: 3)))
          .toIso8601String(),
    };
  }

  dynamic _echo(Object? body) {
    if (body is Map) {
      final m = Map<String, dynamic>.from(body);
      m.putIfAbsent('id', () => 'mock-${_autoId++}');
      return m;
    }
    return body;
  }

  // --- Inventory batch emulation -------------------------------------------
  //
  // `/inventory/batches` mutations (create/adjust/consume/move/patch/delete)
  // need to keep returning a full batch shape (PantryItemDto has several
  // required fields), not a plain echo of the request body. This mirrors just
  // enough of the real quantity/status bookkeeping for the mock to stay usable
  // for browsing/demoing the pantry without a backend.

  static const _inventoryBatchesPath = ApiPaths.inventoryBatches;

  Future<List<Map<String, dynamic>>> _inventoryItems() async {
    final doc = await _loadKey('inventory_batches') as Map<String, dynamic>;
    return (doc['items'] as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> _inventoryBatchById(String id) async {
    final items = await _inventoryItems();
    return _clone(
          items.firstWhere(
            (i) => i['id'] == id,
            orElse: () =>
                throw MockFixtureException('Không có inventory batch "$id"'),
          ),
        )
        as Map<String, dynamic>;
  }

  /// Applies [apply] to the cached batch and writes it back so later GETs see it.
  Future<Map<String, dynamic>> _mutateInventoryBatch(
    String id,
    Map<String, dynamic> Function(Map<String, dynamic> batch) apply,
  ) async {
    final items = await _inventoryItems();
    final idx = items.indexWhere((i) => i['id'] == id);
    if (idx < 0) {
      throw MockFixtureException('Không có inventory batch "$id"');
    }
    final updated = apply(Map<String, dynamic>.from(items[idx]));
    updated['updated_at'] = DateTime.now().toIso8601String();
    items[idx] = updated;
    return _clone(updated) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> _createInventoryBatch(Map<String, dynamic> body) async {
    final enteredAt = DateTime.now().toUtc();
    final now = enteredAt.toIso8601String();
    final quantity = body['quantity'];
    final batch = <String, dynamic>{
      'id': 'mock-${_autoId++}',
      'master_ingredient_id': body['master_ingredient_id'],
      'custom_name': body['custom_name'],
      'ingredient_name': body['custom_name'] ?? 'Nguyên liệu',
      'batch_type': 'RAW_INGREDIENT',
      'initial_quantity': quantity,
      'current_quantity': quantity,
      'unit': body['unit'],
      'storage_mode': body['storage_mode'],
      'status': 'ACTIVE',
      'purchased_at': body['purchased_at'],
      'packaged_at': body['packaged_at'],
      'stored_at': body['stored_at'],
      'expires_at': body['expires_at'] ?? enteredAt.add(const Duration(days: 3)).toIso8601String(),
      'expiration_source': body['expires_at'] != null
          ? 'MANUFACTURER'
          : 'ESTIMATED',
      'unit_cost': body['unit_cost'],
      'note': body['note'],
      'media_url': body['media_url'],
      'source': 'MANUAL',
      'source_cooking_session_id': null,
      'created_at': now,
      'updated_at': now,
      'archived_at': null,
    };
    (await _inventoryItems()).add(batch);
    return _clone(batch) as Map<String, dynamic>;
  }

  static const _mockRecipeIdentities = <String, Map<String, String>>{
    'd1': {'Ức gà': 'i5', 'Cà chua bi': 'i1', 'Bơ': 'i-avocado', 'Xà lách': 'i-lettuce'},
    'd2': {'Cà chua bi': 'i1', 'Cải bó xôi': 'i6', 'Nước mắm': 'i10'},
    'd3': {'Trứng gà': 'i2', 'Hành lá': 'i3', 'Nước mắm': 'i10'},
    'd4': {'Thịt ba chỉ': 'i4', 'Nước mắm': 'i10'},
    'd5': {'Đậu hũ non': 'i-tofu', 'Cà chua bi': 'i1', 'Hành lá': 'i3'},
    'd6': {'Cải bó xôi': 'i6'},
  };

  static double? _mockUnitMultiplier(String from, String to) {
    const units = {'g': ('mass', 1.0), 'GRAM': ('mass', 1.0), 'kg': ('mass', 1000.0), 'KG': ('mass', 1000.0), 'ml': ('volume', 1.0), 'ML': ('volume', 1.0), 'l': ('volume', 1000.0), 'LITER': ('volume', 1000.0), 'PIECE': ('piece', 1.0), 'cai': ('piece', 1.0), 'qua': ('fruit', 1.0), 'bo': ('bunch', 1.0), 'hop': ('box', 1.0), 'goi': ('pack', 1.0), 'PACK': ('pack', 1.0), 'chai': ('bottle', 1.0), 'lon': ('can', 1.0), 'lat': ('slice', 1.0), 'thia': ('spoon', 1.0)};
    final a = units[from];
    final b = units[to];
    return a == null || b == null || a.$1 != b.$1 ? null : a.$2 / b.$2;
  }

  Future<Map<String, dynamic>> _recipeAvailability(Map<String, dynamic> body, {
    Map<String, double>? balances, DateTime? plannedAt,
  }) async {
    final recipeId = body['recipe_id'] as String;
    final recipeIdentities = _mockRecipeIdentities[recipeId];
    if (recipeIdentities == null) {
      throw MockFixtureException('Mock recipe availability is unavailable for $recipeId');
    }
    final recipe = getLocalDish(recipeId);
    final catalog = await _loadKey('ingredients') as Map<String, dynamic>;
    final catalogIds = (catalog['items'] as List)
        .map((item) => (item as Map<String, dynamic>)['id'])
        .toSet();
    DateTime? expires(Map<String, dynamic> b) => DateTime.tryParse(b['expires_at'] as String? ?? '');
    final batches = [...await _inventoryItems()]..sort((a, b) {
      final left = expires(a), right = expires(b);
      return left == null ? (right == null ? 0 : 1) : right == null ? -1 : left.compareTo(right);
    });
    final remaining = balances ?? <String, double>{};
    final results = <Map<String, dynamic>>[];
    final deductions = <Map<String, dynamic>>[];
    final servings = (body['servings'] as num).toDouble();
    final factor = servings / recipe.servings;
    final at = plannedAt ?? DateTime.now();
    bool usable(Map<String, dynamic> batch) {
      final expiry = expires(batch);
      return batch['status'] == 'ACTIVE' && batch['freshcheck_spoiled_at'] == null &&
          (expiry == null || expiry.isAfter(at));
    }
    for (final (index, ingredient) in recipe.ingredients.indexed) {
      if (plannedAt != null && ingredient.isSeasoning) continue;
      final id = recipeIdentities[ingredient.name];
      final unit = ingredient.unit.wire;
      final required = ingredient.quantityKnown ? ingredient.quantity * factor : null;
      var unknown = id == null || !catalogIds.contains(id) || required == null;
      var available = 0.0;
      for (final batch in batches) {
        if (!usable(batch)) continue;
        if (batch['master_ingredient_id'] == null) {
          unknown = true;
          continue;
        }
        if (batch['master_ingredient_id'] != id) continue;
        final conversion = _mockUnitMultiplier(batch['unit'] as String? ?? '', unit);
        final stock = batch['current_quantity'] as num?;
        if (conversion == null || stock == null) {
          unknown = true;
          continue;
        }
        final batchId = batch['id'] as String;
        available += (remaining[batchId] ?? stock.toDouble()) * conversion;
      }
      final enough = required != null && available >= required;
      final state = unknown ? 'unknown' : enough ? 'sufficient' : 'shortage';
      if (required != null && state != 'unknown') {
        var needed = required;
        for (final batch in batches) {
          if (needed <= 0 || batch['master_ingredient_id'] != id || !usable(batch)) continue;
          final conversion = _mockUnitMultiplier(batch['unit'] as String? ?? '', unit);
          final stock = batch['current_quantity'] as num?;
          if (conversion == null || stock == null) continue;
          final batchId = batch['id'] as String;
          final current = remaining[batchId] ?? stock.toDouble();
          final used = (needed / conversion).clamp(0.0, current);
          if (used > 0) {
            deductions.add({
              'recipe_ingredient_id': '$recipeId-$index',
              'master_ingredient_id': id,
              'batch_id': batchId,
              'quantity': used,
              'unit': batch['unit'],
              'recipe_quantity': used * conversion,
              'recipe_unit': unit,
              'expires_at': batch['expires_at'],
            });
          }
          remaining[batchId] = current - used;
          needed -= used * conversion;
        }
      }
      results.add({
        'recipe_ingredient_id': '$recipeId-$index',
        'ingredient_name': ingredient.name,
        'required_quantity': required,
        'unit': unit,
        'available_quantity': state == 'unknown' ? null : available,
        'missing_quantity': state == 'unknown' ? null : (required! - available).clamp(0.0, double.infinity),
        'state': state,
        'is_optional': ingredient.isSeasoning,
      });
    }
    final requiredItems = results.where((item) => item['is_optional'] != true);
    return {
      'recipe_id': body['recipe_id'],
      'servings': servings,
      'items': results,
      'proposed_deductions': deductions,
      'state': requiredItems.any((e) => e['state'] == 'unknown')
          ? 'unknown'
          : requiredItems.any((e) => e['state'] == 'shortage')
              ? 'shortage'
              : 'sufficient',
    };
  }

  /// Mock-only transaction. Re-checks both the proposal and inventory snapshot
  /// before updating any cached batch; unsupported modes never mutate stock.
  Future<Map<String, dynamic>> _completeMockCooking(Map<String, dynamic> body) async {
    final mode = body['consumption_mode'];
    final explicit = mode == 'CUSTOM' || mode == 'USE_ALL_MATCHED';
    if (!explicit && mode != 'EXACT' && mode != 'HALF') {
      throw const AppException('Unsupported mock consumption mode', statusCode: 422);
    }
    final selections = body['consumptions'];
    if (explicit ? selections is! List || (mode != 'CUSTOM' && selections.isEmpty) : selections != null && (selections is! List || selections.isNotEmpty)) {
      throw const AppException('Invalid mock consumption selections', statusCode: 422);
    }
    final expected = body['expected_deductions'];
    if (expected is! List || body['recipe_id'] is! String ||
        body['servings'] is! num || (body['servings'] as num) <= 0) {
      throw const AppException('Invalid mock completion request', statusCode: 422);
    }
    final before = jsonEncode(await _inventoryItems());
    final request = {'recipe_id': body['recipe_id'], 'servings': body['servings']};
    final availability = await _recipeAvailability(request);
    if (availability['state'] == 'unknown' ||
        (availability['items'] as List).any((row) => row['is_optional'] != true && row['state'] == 'unknown') ||
        (mode != 'CUSTOM' && availability['state'] != 'sufficient')) {
      throw const AppException('Mock inventory is insufficient or unknown', statusCode: 409);
    }
    final actual = (availability['proposed_deductions'] as List).cast<Map<String, dynamic>>();
    const fields = ['recipe_ingredient_id', 'master_ingredient_id', 'batch_id', 'quantity', 'unit'];
    String key(Map item) => '${item['recipe_ingredient_id']}:${item['batch_id']}';
    final byKey = <String, Map<String, dynamic>>{};
    for (final item in actual) {
      if (byKey.containsKey(key(item))) {
        throw const AppException('Duplicate allocation', statusCode: 409);
      }
      byKey[key(item)] = item;
    }
    final seen = <String>{};
    if (expected.length != actual.length) {
      throw const AppException('Stale mock availability', statusCode: 409);
    }
    for (final entry in expected) {
      if (entry is! Map || !seen.add(key(entry))) {
        throw const AppException('Invalid expected allocation', statusCode: 409);
      }
      final current = byKey[key(entry)];
      if (current == null || fields.any((field) => current[field] != entry[field])) {
        throw const AppException('Stale mock availability', statusCode: 409);
      }
    }
    final selected = mode == 'HALF'
        ? await _recipeAvailability({'recipe_id': body['recipe_id'], 'servings': (body['servings'] as num) / 2})
        : availability;
    if (mode != 'CUSTOM' && selected['state'] != 'sufficient') {
      throw const AppException('Mock inventory is insufficient or unknown', statusCode: 409);
    }
    final items = await _inventoryItems();
    if (jsonEncode(items) != before) {
      throw const AppException('Mock inventory changed during completion', statusCode: 409);
    }
    final totals = <String, double>{};
    final consumptions = <Map<String, dynamic>>[];
    if (explicit) {
      final recipeId = body['recipe_id'] as String;
      final recipe = getLocalDish(recipeId);
      final identities = _mockRecipeIdentities[recipeId]!;
      final rows = (availability['items'] as List).cast<Map<String, dynamic>>();
      final covered = <String, double>{};
      final usedBatches = <String>{};
      for (final raw in selections as List) {
        if (raw is! Map || raw['recipe_ingredient_id'] is! String ||
            raw['inventory_batch_id'] is! String) {
          throw const AppException('Invalid mock consumption', statusCode: 422);
        }
        final lineId = raw['recipe_ingredient_id'] as String;
        final batchId = raw['inventory_batch_id'] as String;
        if (!usedBatches.add(batchId)) {
          throw const AppException('Duplicate mock batch selection', statusCode: 422);
        }
        final lineIndex = rows.indexWhere((row) => row['recipe_ingredient_id'] == lineId);
        final batchIndex = items.indexWhere((batch) => batch['id'] == batchId);
        if (lineIndex < 0 || batchIndex < 0) {
          throw const AppException('Unknown mock recipe line or batch', statusCode: 409);
        }
        final row = rows[lineIndex];
        final batch = items[batchIndex];
        final masterId = identities[recipe.ingredients[lineIndex].name];
        final expiry = DateTime.tryParse(batch['expires_at'] as String? ?? '');
        final conversion = _mockUnitMultiplier(batch['unit'] as String? ?? '', row['unit'] as String);
        final current = batch['current_quantity'];
        final requested = raw['quantity'];
        if (masterId == null || row['state'] == 'unknown' ||
            batch['master_ingredient_id'] != masterId || batch['status'] != 'ACTIVE' ||
            (expiry != null && !expiry.isAfter(DateTime.now())) ||
            conversion == null || current is! num || !current.isFinite ||
            (raw.containsKey('unit') && raw['unit'] != batch['unit']) ||
            (mode == 'CUSTOM' && (requested is! num || !requested.isFinite || requested <= 0)) ||
            (mode == 'USE_ALL_MATCHED' && requested != null)) {
          throw const AppException('Invalid or incompatible mock batch selection', statusCode: 409);
        }
        final quantity = mode == 'CUSTOM' ? (requested as num).toDouble() : current.toDouble();
        if (quantity <= 0 || quantity > current) {
          throw const AppException('Insufficient mock batch', statusCode: 409);
        }
        totals[batchId] = (totals[batchId] ?? 0) + quantity;
        covered[lineId] = (covered[lineId] ?? 0) + quantity * conversion;
        consumptions.add({
          'recipe_ingredient_id': lineId,
          'inventory_batch_id': batchId,
          'quantity': quantity,
          'unit': batch['unit'],
        });
      }
      for (final row in rows) {
        if (mode == 'CUSTOM' || row['is_optional'] == true) continue;
        final required = row['required_quantity'] as num?;
        if (required == null || (covered[row['recipe_ingredient_id']] ?? 0) + 1e-9 < required) {
          throw const AppException('Selected mock batches do not cover the recipe', statusCode: 409);
        }
      }
    } else {
      for (final deduction in selected['proposed_deductions'] as List) {
        final line = deduction as Map<String, dynamic>;
        final id = line['batch_id'] as String;
        final quantity = (line['quantity'] as num).toDouble();
        totals[id] = (totals[id] ?? 0) + quantity;
        consumptions.add({
          'recipe_ingredient_id': line['recipe_ingredient_id'],
          'inventory_batch_id': id,
          'quantity': quantity,
          'unit': line['unit'],
        });
      }
    }
    final updates = <int, Map<String, dynamic>>{};
    for (final entry in totals.entries) {
      final index = items.indexWhere((item) => item['id'] == entry.key);
      if (index < 0 || items[index]['status'] != 'ACTIVE') {
        throw const AppException('Mock batch no longer available', statusCode: 409);
      }
      final current = (items[index]['current_quantity'] as num).toDouble();
      if (entry.value <= 0 || current < entry.value) {
        throw const AppException('Insufficient mock batch', statusCode: 409);
      }
      final balance = current - entry.value;
      updates[index] = {
        ...items[index],
        'current_quantity': balance,
        'status': balance == 0 ? 'DEPLETED' : 'ACTIVE',
        'updated_at': DateTime.now().toIso8601String(),
      };
    }
    for (final entry in updates.entries) {
      items[entry.key] = entry.value;
    }
    return {'updated_batches': _clone(updates.values.toList()), 'consumptions': consumptions};
  }

  /// `/inventory/batches/{id}[/action]` → the `{id}` segment, or null when the
  /// path is the bare collection.
  String? _inventoryBatchIdFromPath(String path) {
    if (!path.startsWith('$_inventoryBatchesPath/')) return null;
    final rest = path.substring('$_inventoryBatchesPath/'.length);
    return rest.split('/').first;
  }

  // --- Inventory ledger emulation ----------------------------------------
  final _inventoryLedger = <Map<String, dynamic>>[];
  var _ledgerSeeded = false;

  /// One INITIAL_STOCK row per fixture batch, added the first time the ledger
  /// is read so a fresh demo has something to show.
  Future<void> _seedLedgerOnce() async {
    if (_ledgerSeeded) return;
    _ledgerSeeded = true;
    final items = await _inventoryItems();
    for (final b in items) {
      final qty = (b['current_quantity'] as num).toDouble();
      _inventoryLedger.add({
        'id': 'mock-led-${_autoId++}',
        'inventory_batch_id': b['id'],
        'event_type': 'INITIAL_STOCK',
        'quantity_before': 0,
        'quantity_delta': qty,
        'quantity_after': qty,
        'unit': b['unit'],
        'cooking_session_id': null,
        'idempotency_key': null,
        'reason': 'Nhập kho ban đầu',
        'created_at': b['created_at'] ?? DateTime.now().toIso8601String(),
      });
    }
  }

  void _recordLedger({
    required String batchId,
    required String eventType,
    required num before,
    required num after,
    required Object? unit,
    String? reason,
    String? cookingSessionId,
  }) {
    _inventoryLedger.insert(0, {
      'id': 'mock-led-${_autoId++}',
      'inventory_batch_id': batchId,
      'event_type': eventType,
      'quantity_before': before,
      'quantity_delta': after - before,
      'quantity_after': after,
      'unit': unit,
      'cooking_session_id': cookingSessionId,
      'idempotency_key': null,
      'reason': reason,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<Map<String, dynamic>> _inventoryLedgerPage(
    Map<String, dynamic> query,
  ) async {
    await _seedLedgerOnce();
    final batchId = query['batch_id'] as String?;
    final eventType = query['event_type'] as String?;
    final page = int.tryParse('${query['page'] ?? 1}') ?? 1;
    final perPage = int.tryParse('${query['per_page'] ?? 30}') ?? 30;
    final filtered = _inventoryLedger.where((e) {
      if (batchId != null && e['inventory_batch_id'] != batchId) return false;
      if (eventType != null && e['event_type'] != eventType) return false;
      return true;
    }).toList()..sort((a, b) {
      final time = DateTime.parse(b['created_at'] as String)
          .compareTo(DateTime.parse(a['created_at'] as String));
      return time != 0 ? time : (b['id'] as String).compareTo(a['id'] as String);
    });
    final start = (page - 1) * perPage;
    final slice = start >= filtered.length
        ? <Map<String, dynamic>>[]
        : filtered.sublist(start, (start + perPage).clamp(0, filtered.length));
    final batches = {for (final b in await _inventoryItems()) b['id']: b};
    return {
      'items': [for (final row in slice) {
        ...row,
        'ingredient_id': batches[row['inventory_batch_id']]?['master_ingredient_id'],
        'ingredient_name': batches[row['inventory_batch_id']]?['ingredient_name'] ??
            batches[row['inventory_batch_id']]?['custom_name'],
      }],
      'total': filtered.length,
      'page': page,
      'per_page': perPage,
    };
  }

  // --- Meal plan emulation --------------------------------------------------
  //
  // The backend has no "current week" / seed-data concept — plans and items
  // are plain CRUD, same as a fresh backend user would see. Kept as an
  // in-memory list for the mock session (starts empty, not persisted).

  final _mealPlans = <Map<String, dynamic>>[];
  static final _mealPlanItemPath = RegExp(
    r'^/meal-plans/([^/]+)/items/([^/]+)$',
  );

  Map<String, dynamic> _findMealPlan(String id) => _mealPlans.firstWhere(
    (p) => p['id'] == id,
    orElse: () => throw MockFixtureException('Không có meal plan "$id"'),
  );

  Map<String, dynamic> _createMealPlan(Map<String, dynamic> body) {
    final plan = {
      'id': 'mock-plan-${_autoId++}',
      'name': body['name'],
      'starts_on': body['starts_on'],
      'ends_on': body['ends_on'],
      'items': <Map<String, dynamic>>[],
    };
    _mealPlans.add(plan);
    return plan;
  }

  MealPlanProfile get _mealProfile => MealPlanProfile.fromPreferencesMap(
      _mockProfile['preferences'] as Map<String, dynamic>? ?? {});

  DateTime _plannedUse(DateTime day, MealSlot slot, DateTime now) {
    final end = mealSlotDeadline(day, slot);
    final scheduled = switch (slot) {
      MealSlot.breakfast => end.subtract(const Duration(hours: 5)),
      MealSlot.lunch => end.subtract(const Duration(hours: 6, minutes: 30)),
      MealSlot.dinner => end.subtract(const Duration(hours: 5, minutes: 30)),
      MealSlot.snack => end.subtract(const Duration(microseconds: 1)),
    };
    return scheduled.isBefore(now) ? now : scheduled;
  }

  List<Map<String, dynamic>> _openReservations(DateTime now) => [
    for (final plan in _mealPlans)
      for (final row in (plan['items'] as List).cast<Map<String, dynamic>>())
        if (row['status'] == 'PLANNED' && !mealSlotHasPassed(DateTime.parse(row['planned_for']),
            MealSlot.fromWire(row['meal_slot']), now: now))
          {...row, 'meal_plan_id': plan['id']},
  ]..sort((a, b) => int.parse((a['id'] as String).split('-').last)
      .compareTo(int.parse((b['id'] as String).split('-').last)));

  Future<Map<String, dynamic>> _slotChoices(Map<String, dynamic> body) async {
    final day = DateTime.parse(body['starts_on'] as String);
    final slot = (body['slots'] as List).single as String;
    final balances = <String, double>{};
    final choices = <Map<String, dynamic>>[];
    final now = DateTime.now();
    if (_mealProfile.allows(day, slot) && !mealSlotHasPassed(day, MealSlot.fromWire(slot), now: now)) {
      for (final row in _openReservations(now)) {
        final date = DateTime.parse(row['planned_for'] as String);
        if (row['id'] == body['replacing_item_id'] && day == date && row['meal_slot'] == slot) continue;
        await _recipeAvailability(row, balances: balances, plannedAt: _plannedUse(date, MealSlot.fromWire(row['meal_slot']), now));
      }
      final suggestions = await post(ApiPaths.recommendations, body: {'items': []});
      for (final recipe in suggestions['items'] as List) {
        if (!_mockRecipeIdentities.containsKey(recipe['recipe_id'])) continue;
        final preview = await _recipeAvailability({'recipe_id': recipe['recipe_id'], 'servings': body['servings']},
            balances: {...balances}, plannedAt: _plannedUse(day, MealSlot.fromWire(slot), now));
        final required = (preview['items'] as List).where((i) => i['is_optional'] != true);
        if (required.any((i) => i['state'] == 'unknown')) continue;
        choices.add({
          'media_url': recipe['media_url'] ?? recipe['recipe_image_url'],
          'recipe_id': recipe['recipe_id'], 'recipe_name': recipe['recipe_name'], 'servings': body['servings'],
          'planned_for': body['starts_on'], 'meal_slot': slot,
          'missing_ingredients': required.where((i) => i['state'] == 'shortage').length,
        });
      }
      choices.sort((a, b) => (a['missing_ingredients'] as int).compareTo(b['missing_ingredients'] as int));
    }
    return {'status': 'FEASIBLE', 'items': choices, 'warnings': <String>[]};
  }

  Map<String, dynamic> _createMealPlanItem(
    String planId,
    Map<String, dynamic> body,
  ) {
    if (!_mealProfile.allows(DateTime.parse(body['planned_for'] as String), body['meal_slot'] as String)) {
      throw const ConflictFailure(message: 'Meal slot is disabled in the saved schedule');
    }
    final item = {
      'id': 'mock-item-${_autoId++}',
      'recipe_id': body['recipe_id'],
      'recipe_name': null,
      'planned_for': body['planned_for'],
      'meal_slot': body['meal_slot'],
      'servings': body['servings'],
      'status': 'PLANNED',
    };
    (_findMealPlan(planId)['items'] as List).add(item);
    return item;
  }

  Map<String, dynamic> _updateMealPlanItem(
    String planId,
    String itemId,
    Map<String, dynamic> body,
  ) {
    final items = (_findMealPlan(planId)['items'] as List)
        .cast<Map<String, dynamic>>();
    final idx = items.indexWhere((i) => i['id'] == itemId);
    if (idx < 0) {
      throw MockFixtureException('Không có meal-plan item "$itemId"');
    }
    if (items[idx]['status'] == 'COMPLETED') throw const ConflictFailure(message: 'Completed meals cannot change');
    final updated = {...items[idx], ...body};
    if (updated['status'] != 'SKIPPED' &&
        !_mealProfile.allows(DateTime.parse(updated['planned_for'] as String), updated['meal_slot'] as String)) {
      throw const ConflictFailure(message: 'Meal slot is disabled in the saved schedule');
    }
    items[idx] = updated;
    return updated;
  }

  void _deleteMealPlanItem(String planId, String itemId) {
    (_findMealPlan(planId)['items'] as List).removeWhere(
      (i) => (i as Map)['id'] == itemId,
    );
  }

  // --- Shopping list emulation -----------------------------------------------

  final _shoppingLists = <Map<String, dynamic>>[];
  static final _shoppingListItemPath = RegExp(
    r'^/shopping-lists/([^/]+)/items/([^/]+)$',
  );

  Map<String, dynamic> _findShoppingList(String id) =>
      _shoppingLists.firstWhere(
        (l) => l['id'] == id,
        orElse: () =>
            throw MockFixtureException('Không có shopping list "$id"'),
      );

  Future<List<Map<String, dynamic>>> _shoppingProjection(
    String planId, List? scope, List<Map<String, dynamic>> cart,
  ) async {
    final balances = <String, double>{};
    final totals = <(String, MeasurementUnit), Map<String, dynamic>>{};
    final now = DateTime.now();
    for (final row in _openReservations(now)) {
      final day = DateTime.parse(row['planned_for']);
      final availability = await _recipeAvailability(row, balances: balances,
          plannedAt: _plannedUse(day, MealSlot.fromWire(row['meal_slot']), now));
      if (row['meal_plan_id'] != planId || (scope != null && !scope.any((s) =>
          s['planned_for'] == row['planned_for'] && s['meal_slot'] == row['meal_slot']))) continue;
      for (final line in availability['items'] as List) {
        final required = line['required_quantity'] as num?;
        if (required == null) throw MockFixtureException('Unknown quantity for ${line['ingredient_name']}');
        final unit = MeasurementUnit.fromWire(line['unit']);
        final target = CartTarget(line['ingredient_name'], required.toDouble(), unit);
        final total = totals.putIfAbsent(target.key, () => <String, dynamic>{
          'name': target.name, 'unit': target.toJson()['unit'],
          'master_ingredient_id': _mockRecipeIdentities[row['recipe_id']]?[target.name],
          'required_quantity': 0.0, 'available_quantity': 0.0, 'source_recipe_ids': <String>[],
        });
        total['required_quantity'] += target.quantity;
        final missing = (line['missing_quantity'] as num?) ?? required;
        total['available_quantity'] += target.quantity - missing * CartTarget.factor(unit);
        (total['source_recipe_ids'] as List).add(row['recipe_id']);
      }
    }
    for (final total in totals.values) {
      final gap = (total['required_quantity'] - total['available_quantity']) as double;
      var covered = 0.0;
      for (final item in cart) {
        if (item['is_checked'] == true || (item['is_generated'] == true && item['picked'] != true)) continue;
        final matches = item['master_ingredient_id'] != null
            ? item['master_ingredient_id'] == total['master_ingredient_id']
            : (item['custom_name'] ?? item['name']) == total['name'];
        final factor = _mockUnitMultiplier(item['unit'], total['unit']);
        if (matches && factor != null) covered += (item['missing_quantity'] as num) * factor;
      }
      total['covered_by_cart'] = covered.clamp(0, gap);
      total['missing_quantity'] = gap - total['covered_by_cart'];
    }
    return totals.values.toList();
  }

  Future<Map<String, dynamic>> _generateShoppingList(Map<String, dynamic> body) async {
    final existing = _shoppingLists.lastWhereOrNull((list) => list['status'] == 'ACTIVE');
    final list = existing ?? <String, dynamic>{
      'id': 'mock-list-${_autoId++}', 'status': 'ACTIVE', 'items': <Map<String, dynamic>>[],
    };
    final scope = body.containsKey('meal_scope') || body['meal_plan_id'] != list['meal_plan_id']
        ? body['meal_scope'] : list['meal_scope'];
    final cart = (list['items'] as List).cast<Map<String, dynamic>>();
    final totals = await _shoppingProjection(body['meal_plan_id'], scope, cart);
    final editable = [for (final i in cart) if (i['is_generated'] == true && i['is_checked'] != true && i['picked'] != true) i];
    for (final line in totals.where((l) => l['missing_quantity'] > 1e-9)) {
      final prior = editable.firstWhereOrNull((i) =>
          i['unit'] == line['unit'] && i['master_ingredient_id'] == line['master_ingredient_id'] &&
          (line['master_ingredient_id'] != null || i['name'] == line['name']));
      if (prior == null) {
        cart.add({...line, 'id': 'mock-sli-${_autoId++}', 'is_checked': false, 'is_generated': true});
      } else {
        prior.addAll(line);
        editable.remove(prior);
      }
    }
    cart.removeWhere(editable.contains);
    list.addAll({'meal_plan_id': body['meal_plan_id'], 'meal_scope': scope, 'generated_at': DateTime.now().toIso8601String()});
    if (existing == null) _shoppingLists.add(list);
    return {for (final key in ['id', 'meal_plan_id', 'status', 'generated_at']) key: list[key]};
  }

  Map<String, dynamic> _createShoppingListItem(
    String listId,
    Map<String, dynamic> body,
  ) {
    final quantity = body['quantity'];
    final item = {
      'id': 'mock-sli-${_autoId++}',
      'master_ingredient_id': body['master_ingredient_id'],
      'custom_name': body['custom_name'],
      'name': body['custom_name'] ?? 'Món mới',
      'required_quantity': quantity,
      'available_quantity': 0,
      'missing_quantity': quantity,
      'unit': body['unit'],
      'estimated_cost': body['estimated_cost'],
      'is_checked': false,
      'is_generated': false,
      'source_recipe_ids': <String>[],
      'inventory_batch_id': null,
    };
    (_findShoppingList(listId)['items'] as List).add(item);
    return item;
  }

  Map<String, dynamic> _updateShoppingListItem(
    String listId,
    String itemId,
    Map<String, dynamic> body,
  ) {
    final items = (_findShoppingList(listId)['items'] as List)
        .cast<Map<String, dynamic>>();
    final idx = items.indexWhere((i) => i['id'] == itemId);
    if (idx < 0) {
      throw MockFixtureException('Không có shopping-list item "$itemId"');
    }
    final updated = Map<String, dynamic>.from(items[idx]);
    if (body.containsKey('checked')) updated['is_checked'] = body['checked'];
    if (body.containsKey('quantity')) {
      updated['missing_quantity'] = body['quantity'];
    }
    if (body.containsKey('estimated_cost')) {
      updated['estimated_cost'] = body['estimated_cost'];
    }
    if (body['purchase'] != null) {
      updated['inventory_batch_id'] = 'mock-${_autoId++}';
    }
    items[idx] = updated;
    return updated;
  }

  void _deleteShoppingListItem(String listId, String itemId) {
    (_findShoppingList(listId)['items'] as List).removeWhere(
      (i) => (i as Map)['id'] == itemId,
    );
  }

  // --- Favorites emulation --------------------------------------------------
  final _favoriteRecipeIds = <String>{'d1'};
  final _favoriteMenus = <Map<String, dynamic>>[
    {
      'id': 'mock-menu-1',
      'name': 'Bữa cơm gia đình',
      'description': 'Các món canh và mặn quen thuộc',
      'item_count': 1,
      'items': <Map<String, dynamic>>[
        {
          'id': 'mock-fav-item-1',
          'recipe_id': 'd1',
          'recipe_name': 'Canh chua cá lóc',
          'recipe_image_url': null,
          'created_at': '2026-03-01T08:00:00Z',
        },
      ],
      'created_at': '2026-03-01T08:00:00Z',
      'updated_at': '2026-03-01T08:00:00Z',
    },
  ];

  Map<String, dynamic> _findFavoriteMenu(String id) =>
      _favoriteMenus.firstWhere(
        (m) => m['id'] == id,
        orElse: () =>
            throw MockFixtureException('Không có favorite menu "$id"'),
      );

  Map<String, dynamic> _createFavoriteMenu(Map<String, dynamic> body) {
    final now = DateTime.now().toIso8601String();
    final menu = {
      'id': 'mock-fav-menu-${_autoId++}',
      'name': body['name'],
      'description': body['description'],
      'item_count': 0,
      'items': <Map<String, dynamic>>[],
      'created_at': now,
      'updated_at': now,
    };
    _favoriteMenus.add(menu);
    return menu;
  }

  Map<String, dynamic> _updateFavoriteMenu(
    String menuId,
    Map<String, dynamic> body,
  ) {
    final menu = _findFavoriteMenu(menuId);
    if (body.containsKey('name')) menu['name'] = body['name'];
    if (body.containsKey('description')) {
      menu['description'] = body['description'];
    }
    menu['updated_at'] = DateTime.now().toIso8601String();
    return menu;
  }

  void _deleteFavoriteMenu(String menuId) {
    _favoriteMenus.removeWhere((m) => m['id'] == menuId);
  }

  Map<String, dynamic> _addFavoriteMenuItem(
    String menuId,
    Map<String, dynamic> body,
  ) {
    final menu = _findFavoriteMenu(menuId);
    final recipeId = body['recipe_id'] as String;
    final item = {
      'id': 'mock-fav-item-${_autoId++}',
      'recipe_id': recipeId,
      'recipe_name': recipeId == 'd1'
          ? 'Canh chua cá lóc'
          : 'Món ngon #$recipeId',
      'recipe_image_url': null,
      'created_at': DateTime.now().toIso8601String(),
    };
    (menu['items'] as List).add(item);
    menu['item_count'] = (menu['items'] as List).length;
    return item;
  }

  void _deleteFavoriteMenuItem(String menuId, String itemId) {
    final menu = _findFavoriteMenu(menuId);
    (menu['items'] as List).removeWhere((i) => (i as Map)['id'] == itemId);
    menu['item_count'] = (menu['items'] as List).length;
  }

  // --- Cooking emulation -------------------------------------------------
  //
  // The backend's 3-step flow always goes through a meal-plan item. The mock
  // resolves the item's recipe against the single canned `recipe.json`
  // fixture and matches its ingredients against the cached inventory batches
  // by name (best-effort — no real catalog to join master_ingredient_id
  // against here).

  final _cookingSessions = <Map<String, dynamic>>[];
  final _cookingCorrections = <String, double>{};
  final _correctionReceipts = <String, String>{};

  Future<Map<String, dynamic>> _correctionState(String sessionId, String batchId) async {
    final history = _cookingHistory.firstWhere((row) => row['session_id'] == sessionId);
    final lines = (history['consumptions'] as List).cast<Map<String, dynamic>>()
        .where((row) => row['inventory_batch_id'] == batchId).toList();
    if (lines.isEmpty) throw MockFixtureException('Cooking batch not found');
    final original = lines.fold<double>(0, (sum, row) => sum + (row['quantity'] as num).toDouble());
    final batch = (await _inventoryItems()).firstWhere((row) => row['id'] == batchId);
    return {'original_quantity': original,
      'corrected_quantity': _cookingCorrections['$sessionId:$batchId'] ?? original,
      'current_stock': batch['current_quantity'], 'unit': lines.first['unit']};
  }

  Future<Map<String, dynamic>> _correctCooking(String sessionId, String batchId,
      Map<String, dynamic> body, String key) async {
    final fingerprint = '$sessionId:$batchId:${jsonEncode(body)}';
    final previous = _correctionReceipts[key];
    if (previous != null) {
      if (previous != fingerprint) throw MockFixtureException('Correction key conflict');
      return {'corrected_quantity': body['corrected_quantity']};
    }
    final state = await _correctionState(sessionId, batchId);
    final expected = (body['expected_quantity'] as num).toDouble();
    final corrected = (body['corrected_quantity'] as num).toDouble();
    final current = (state['corrected_quantity'] as num).toDouble();
    final stock = (state['current_stock'] as num).toDouble();
    if ((expected - current).abs() > 1e-8 || !corrected.isFinite || corrected < 0 ||
        corrected > current + stock || (corrected - current).abs() <= 1e-9) {
      throw MockFixtureException('Correction conflict');
    }
    await _seedLedgerOnce();
    final batch = (await _inventoryItems()).firstWhere((row) => row['id'] == batchId);
    final after = stock + current - corrected;
    batch['current_quantity'] = after;
    batch['status'] = after <= 0 ? 'DEPLETED' : 'ACTIVE';
    _recordLedger(batchId: batchId, eventType: 'CORRECTION', before: stock, after: after,
      unit: batch['unit'], reason: 'Cooking consumption correction', cookingSessionId: sessionId);
    _cookingCorrections['$sessionId:$batchId'] = corrected;
    _correctionReceipts[key] = fingerprint;
    return {'corrected_quantity': corrected};
  }

  /// One canned completed session so the history screen has content without
  /// having to cook something first in the demo.
  final _cookingHistory = <Map<String, dynamic>>[
    {
      'session_id': 'mock-hist-1',
      'recipe_id': 'd1',
      'recipe_name': 'Salad bơ ức gà',
      'meal_plan_item_id': null,
      'servings': 2.0,
      'status': 'COMPLETED',
      'consumption_mode': 'EXACT',
      'completed_at': DateTime.now()
          .subtract(const Duration(days: 3))
          .toIso8601String(),
      'leftover_batch_id': null,
      'consumptions': <Map<String, dynamic>>[
        {
          'recipe_ingredient_id': 'ri2',
          'inventory_batch_id': 'b3',
          'quantity': 200.0,
          'unit': 'GRAM',
        },
        {
          'recipe_ingredient_id': 'ri3',
          'inventory_batch_id': 'b2',
          'quantity': 100.0,
          'unit': 'GRAM',
        },
      ],
    },
  ];

  Map<String, dynamic>? _findMealPlanItem(String itemId) {
    for (final plan in _mealPlans) {
      for (final item in (plan['items'] as List).cast<Map<String, dynamic>>()) {
        if (item['id'] == itemId) return item;
      }
    }
    return null;
  }

  /// Matches `recipe.json`'s ingredients against the cached inventory batches
  /// by name. Shared by preview (read-only) and complete (which also applies
  /// the deduction), so a later re-fetch of the pantry stays consistent with
  /// what preview already showed the user.
  Future<
    ({List<Map<String, dynamic>> proposed, List<Map<String, dynamic>> missing})
  >
  _matchIngredients(
    Map<String, dynamic> recipe,
    List<Map<String, dynamic>> batches,
  ) async {
    final proposed = <Map<String, dynamic>>[];
    final missing = <Map<String, dynamic>>[];
    for (final ing
        in (recipe['ingredients'] as List).cast<Map<String, dynamic>>()) {
      final ingName = (ing['name'] as String).toLowerCase();
      final match = batches.cast<Map<String, dynamic>?>().firstWhere(
        (b) =>
            (b!['ingredient_name'] as String?)?.toLowerCase() == ingName ||
            (b['custom_name'] as String?)?.toLowerCase() == ingName,
        orElse: () => null,
      );
      if (match != null) {
        proposed.add({
          'recipe_ingredient_id': ing['recipe_ingredient_id'],
          'master_ingredient_id': ing['master_ingredient_id'],
          'batch_id': match['id'],
          'quantity': ing['required_quantity'],
          'unit': ing['unit'],
        });
      } else if (ing['is_optional'] != true) {
        missing.add({
          'recipe_ingredient_id': ing['recipe_ingredient_id'],
          'ingredient_name': ing['name'],
          'missing_quantity': ing['required_quantity'],
          'unit': ing['unit'],
        });
      }
    }
    return (proposed: proposed, missing: missing);
  }

  Future<Map<String, dynamic>> _cookingPreview(
    Map<String, dynamic> body,
  ) async {
    final itemId = body['meal_plan_item_id'] as String;
    final item = _findMealPlanItem(itemId);
    if (item == null) {
      throw MockFixtureException('Không có meal-plan item "$itemId"');
    }
    final recipe = await _loadKey('recipe') as Map<String, dynamic>;
    final matched = await _matchIngredients(recipe, await _inventoryItems());
    return {
      'recipe_id': recipe['id'],
      'recipe_name': recipe['name'],
      'servings': item['servings'],
      'proposed_deductions': matched.proposed,
      'missing_ingredients': matched.missing,
    };
  }

  Map<String, dynamic> _createCookingSession(Map<String, dynamic> body) {
    final session = {
      'id': 'mock-session-${_autoId++}',
      'meal_plan_item_id': body['meal_plan_item_id'],
      'status': 'PLANNED',
    };
    _cookingSessions.add(session);
    return session;
  }

  /// Applies the same deduction the client already displayed (see
  /// `CookingController._buildResult`) to the cached inventory batches, so a
  /// later re-fetch of the pantry doesn't "snap back" to un-deducted
  /// quantities.
  Future<Map<String, dynamic>> _completeCookingSession(
    String sessionId,
    Map<String, dynamic> body,
  ) async {
    final session = _cookingSessions.firstWhere(
      (s) => s['id'] == sessionId,
      orElse: () =>
          throw MockFixtureException('Không có cooking session "$sessionId"'),
    );
    session['status'] = 'COMPLETED';

    final item = _findMealPlanItem(session['meal_plan_item_id'] as String);
    if (item == null) return session;
    final recipe = await _loadKey('recipe') as Map<String, dynamic>;
    final items = await _inventoryItems();
    final matched = await _matchIngredients(recipe, items);

    final mode = body['consumption_mode'] as String?;
    final consumptions = (body['consumptions'] as List?)
        ?.cast<Map<String, dynamic>>();

    final recordedConsumptions = <Map<String, dynamic>>[];
    for (final d in matched.proposed) {
      final idx = items.indexWhere((b) => b['id'] == d['batch_id']);
      if (idx < 0) continue;
      final batch = items[idx];
      final current = (batch['current_quantity'] as num).toDouble();
      final proposedQty = (d['quantity'] as num).toDouble();
      final used = switch (mode) {
        'HALF' => proposedQty / 2,
        'USE_ALL_MATCHED' => current,
        'CUSTOM' =>
          (consumptions?.firstWhere(
                        (c) =>
                            c['inventory_batch_id'] == d['batch_id'] &&
                            c['recipe_ingredient_id'] ==
                                d['recipe_ingredient_id'],
                        orElse: () => const {},
                      )['quantity']
                      as num?)
                  ?.toDouble() ??
              proposedQty,
        _ => proposedQty, // EXACT
      };
      final next = (current - used).clamp(0, double.infinity);
      batch['current_quantity'] = next;
      batch['status'] = next <= 0 ? 'DEPLETED' : 'ACTIVE';
      batch['updated_at'] = DateTime.now().toIso8601String();
      recordedConsumptions.add({
        'recipe_ingredient_id': d['recipe_ingredient_id'],
        'inventory_batch_id': d['batch_id'],
        'quantity': used,
        'unit': d['unit'],
      });
    }

    _cookingHistory.insert(0, {
      'session_id': sessionId,
      'recipe_id': recipe['id'],
      'recipe_name': recipe['name'],
      'meal_plan_item_id': session['meal_plan_item_id'],
      'servings': item['servings'],
      'status': 'COMPLETED',
      'consumption_mode': mode ?? 'EXACT',
      'completed_at': DateTime.now().toIso8601String(),
      'leftover_batch_id': null,
      'consumptions': recordedConsumptions,
    });
    return session;
  }

  /// Matches the real backend's narrower `CookedLeftoverResponseDTO` shape
  /// (not a general inventory batch — see `cooked_leftover_dto.dart`).
  Map<String, dynamic> _createLeftoverBatch(
    String sessionId,
    Map<String, dynamic> body,
  ) {
    final now = DateTime.now().toIso8601String();
    final batchId = 'mock-${_autoId++}';
    final hist = _cookingHistory.cast<Map<String, dynamic>?>().firstWhere(
      (h) => h!['session_id'] == sessionId,
      orElse: () => null,
    );
    if (hist != null) hist['leftover_batch_id'] = batchId;
    return {
      'batch_id': batchId,
      'cooking_session_id': sessionId,
      'batch_type': 'COOKED_FOOD',
      'quantity': body['quantity'],
      'unit': body['unit'],
      'storage_mode': body['storage_mode'] ?? 'REFRIGERATED',
      'expires_at': body['expires_at'],
      'created_at': now,
    };
  }

  Map<String, dynamic> _cookingHistoryDetail(String sessionId) {
    final h = _cookingHistory.firstWhere(
      (e) => e['session_id'] == sessionId,
      orElse: () =>
          throw MockFixtureException('Không có cooking session "$sessionId"'),
    );
    return {
      'session': {
        'id': h['session_id'],
        'recipe_id': h['recipe_id'],
        'meal_plan_item_id': h['meal_plan_item_id'],
        'servings': h['servings'],
        'status': h['status'],
        'consumption_mode': h['consumption_mode'],
        'nutrition_snapshot': <String, dynamic>{},
        'completed_at': h['completed_at'],
      },
      'recipe_id': h['recipe_id'],
      'recipe_name': h['recipe_name'],
      'consumptions': h['consumptions'],
      'leftover_batch_id': h['leftover_batch_id'],
      'completed_at': h['completed_at'],
    };
  }

  // ---------------------------------------------------------------------------

  final Map<String, Object?> _notificationPreferences = {
    'near_expiry': true,
    'daily_suggestions': true,
    'weekly_report': true,
    'post_cook_reminder': true,
    'promos_and_tips': false,
    'near_expiry_hour': 8,
    'dnd_start_hour': 22,
    'dnd_end_hour': 7,
  };

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    await Future<void>.delayed(_latency);
    log.d('MOCK GET $path ${query ?? ''}');
    if (path == ApiPaths.profile || path == ApiPaths.me) {
      return _clone(_mockProfile);
    }
    if (path == ApiPaths.notificationPreferences) {
      return Map<String, dynamic>.from(_notificationPreferences);
    }
    final batchId = _inventoryBatchIdFromPath(path);
    if (batchId != null) return _inventoryBatchById(batchId);
    if (path == ApiPaths.aiHealth) {
      return {
        'status': 'ready',
        'catalog_revision': 'catalog-mock-r1',
        'recipe_count': 120,
        'ranker_model': 'LightGBM LambdaMART',
        'model_version': 'lgbm-contextual-v3.1.0',
        'ocr_configured': true,
        'asr_configured': true,
        'latency_ms': 8.0,
      };
    }
    if (path == ApiPaths.recipes) {
      final keyword = (query?['q'] as String? ?? '').trim().toLowerCase();
      final type = query?['dish_type'];
      final page = query?['page'] as int? ?? 1;
      final size = query?['per_page'] as int? ?? 20;
      const dishTypes = {
        'd1': 'Món khai vị / Gỏi', 'd2': 'Canh', 'd3': 'Món chính',
        'd4': 'Món chính', 'd5': 'Món chính', 'd6': 'Canh',
      };
      final list = <Map<String, dynamic>>[];
      for (final entry in dishTypes.entries) {
        final dish = getLocalDish(entry.key);
        if ((type != null && entry.value != type) || !dish.name.toLowerCase().contains(keyword)) continue;
        list.add({
          'id': dish.id, 'name': dish.name, 'default_servings': dish.servings,
          'estimated_cooking_minutes': dish.totalTimeMin, 'tags': {'dish_type': entry.value},
        });
      }
      list.sort((a, b) => (a['name'] as String).toLowerCase().compareTo((b['name'] as String).toLowerCase()));
      return {'items': list.skip((page - 1) * size).take(size).toList(), 'total': list.length, 'page': page, 'per_page': size};
    }
    if (path == ApiPaths.activeShoppingList) {
      return _shoppingLists.reversed.firstWhereOrNull((l) => l['status'] == 'ACTIVE');
    }
    if (path == ApiPaths.shoppingLists) {
      return {
        'items': _shoppingLists
            .map(
              (l) => {
                'id': l['id'],
                'meal_plan_id': l['meal_plan_id'],
                'status': l['status'] ?? 'ACTIVE',
                'generated_at':
                    l['generated_at'] ?? DateTime.now().toIso8601String(),
              },
            )
            .toList(),
        'total': _shoppingLists.length,
      };
    }
    if (path == ApiPaths.freshnessQuestions) {
      return {
        'kb_version': '0.3.0',
        'freshcheck_ingredient_id': 'fc_mock',
        'archetype_id': 'leafy_greens',
        'questions': [
          {
            'axis': 'smell',
            'question_vi': 'Mùi của nguyên liệu như thế nào?',
            'options': [
              {'value': 'fresh', 'label_vi': 'Mùi tự nhiên, thơm tươi'},
              {'value': 'sour', 'label_vi': 'Mùi hơi chua nhẹ'},
              {'value': 'rotten', 'label_vi': 'Mùi hôi, ủng hỏng'},
            ],
            'default': 'fresh',
          },
          {
            'axis': 'appearance',
            'question_vi': 'Màu sắc và trạng thái bề mặt?',
            'options': [
              {'value': 'crisp', 'label_vi': 'Tươi xanh, giòn'},
              {'value': 'wilted', 'label_vi': 'Hơi héo, thâm viền'},
              {'value': 'slimy', 'label_vi': 'Nhũn nhớt, đổi màu lạ'},
            ],
            'default': 'crisp',
          },
        ],
      };
    }
    if (path == ApiPaths.mealPlansList) {
      return {
        'items': _mealPlans,
        'total': _mealPlans.length,
        'limit': 200,
        'offset': 0,
      };
    }
    if (path.startsWith('${ApiPaths.mealPlans}/')) {
      return _clone(
        _findMealPlan(path.substring('${ApiPaths.mealPlans}/'.length)),
      );
    }
    if (path.startsWith('/shopping-lists/') && !path.contains('/items')) {
      return _clone(
        _findShoppingList(path.substring('/shopping-lists/'.length)),
      );
    }
    if (path == ApiPaths.cookingHistory) {
      return {'items': _clone(_cookingHistory)};
    }
    if (path.startsWith('${ApiPaths.cookingSessions}/') && path.contains('/corrections/')) {
      final parts = path.split('/');
      return _correctionState(parts[3], parts[5]);
    }
    if (path.startsWith('${ApiPaths.cookingHistory}/')) {
      final id = path.substring('${ApiPaths.cookingHistory}/'.length);
      return _clone(_cookingHistoryDetail(id));
    }
    if (path == ApiPaths.inventoryLedger) {
      return _inventoryLedgerPage(query ?? const {});
    }
    if (path == ApiPaths.favoriteRecipes) {
      final items = _favoriteRecipeIds
          .map(
            (id) => {
              'recipe_id': id,
              'recipe_name': id == 'd1' ? 'Canh chua cá lóc' : 'Món ngon #$id',
              'recipe_image_url': null,
              'favorited_at': '2026-03-01T08:00:00Z',
            },
          )
          .toList();
      return {'items': items, 'total': items.length, 'limit': 50, 'offset': 0};
    }
    if (path == ApiPaths.favoriteMenus) {
      final items = _favoriteMenus
          .map(
            (m) => {
              'id': m['id'],
              'name': m['name'],
              'description': m['description'],
              'item_count': (m['items'] as List).length,
              'created_at': m['created_at'],
              'updated_at': m['updated_at'],
            },
          )
          .toList();
      return {'items': items};
    }
    if (path.startsWith('${ApiPaths.favoriteMenus}/')) {
      final menuId = path.substring('${ApiPaths.favoriteMenus}/'.length);
      return _clone(_findFavoriteMenu(menuId));
    }
    if (path.startsWith('/recipes/')) {
      final doc = await _loadKey('recipe') as Map<String, dynamic>;
      final recipeId = path.substring('/recipes/'.length);
      final recipe = Map<String, dynamic>.from(doc);
      recipe['id'] = recipeId;
      if (recipeId == 'd2') {
        recipe['name'] = 'Canh chua cá lóc';
      } else if (recipeId == 'd3') {
        recipe['name'] = 'Trứng chiên hành lá';
      } else if (recipeId == 'd4') {
        recipe['name'] = 'Thịt ba chỉ rang cháy cạnh';
      }
      return _clone(recipe);
    }
    if (path == '/reports/usage-history') {
      final period = query?['period'] ?? 'month';
      return {
        'period': period,
        'total_used_count': 12,
        'total_used_kg': 4.65,
        'items': [
          {
            'id': 'use-1',
            'ingredient_name': 'Ức gà tươi',
            'quantity': 350.0,
            'unit': 'GRAM',
            'recipe_name': 'Gà nướng thảo mộc',
            'usage_type': 'COOKING',
            'used_before_expiry': true,
            'used_at': DateTime.now()
                .subtract(const Duration(hours: 3))
                .toIso8601String(),
          },
          {
            'id': 'use-2',
            'ingredient_name': 'Cà chua Đà Lạt',
            'quantity': 200.0,
            'unit': 'GRAM',
            'recipe_name': 'Canh chua cá lóc',
            'usage_type': 'COOKING',
            'used_before_expiry': true,
            'used_at': DateTime.now()
                .subtract(const Duration(days: 1, hours: 2))
                .toIso8601String(),
          },
          {
            'id': 'use-3',
            'ingredient_name': 'Sữa chua không đường',
            'quantity': 100.0,
            'unit': 'GRAM',
            'recipe_name': null,
            'usage_type': 'MANUAL',
            'used_before_expiry': true,
            'used_at': DateTime.now()
                .subtract(const Duration(days: 2))
                .toIso8601String(),
          },
          {
            'id': 'use-4',
            'ingredient_name': 'Thịt ba chỉ',
            'quantity': 400.0,
            'unit': 'GRAM',
            'recipe_name': 'Thịt ba chỉ rang cháy cạnh',
            'usage_type': 'COOKING',
            'used_before_expiry': true,
            'used_at': DateTime.now()
                .subtract(const Duration(days: 3))
                .toIso8601String(),
          },
          {
            'id': 'use-5',
            'ingredient_name': 'Trứng gà Ba Huân',
            'quantity': 4.0,
            'unit': 'PIECE',
            'recipe_name': 'Trứng chiên hành lá',
            'usage_type': 'COOKING',
            'used_before_expiry': true,
            'used_at': DateTime.now()
                .subtract(const Duration(days: 4))
                .toIso8601String(),
          },
        ],
        'page': 1,
        'per_page': 20,
        'total': 5,
      };
    }
    if (path == '/reports/waste-statistics') {
      final period = query?['period'] ?? 'month';
      return {
        'period': period,
        'total_wasted_kg': 0.85,
        'wasted_items_count': 3,
        'by_category': [
          {'category_name': 'Rau củ', 'wasted_kg': 0.50, 'percentage': 58.8},
          {
            'category_name': 'Sữa và Chế phẩm',
            'wasted_kg': 0.20,
            'percentage': 23.5,
          },
          {
            'category_name': 'Thịt và Thủy sản',
            'wasted_kg': 0.15,
            'percentage': 17.7,
          },
        ],
        'waste_reasons': [
          {'reason': 'EXPIRED', 'count': 2, 'percentage': 66.7},
          {'reason': 'SPOILED', 'count': 1, 'percentage': 33.3},
        ],
        'wasted_batches': [
          {
            'batch_id': 'wb-1',
            'ingredient_name': 'Rau cải ngọt',
            'quantity': 300.0,
            'unit': 'GRAM',
            'expired_at': DateTime.now()
                .subtract(const Duration(days: 2))
                .toIso8601String(),
            'discarded_at': DateTime.now()
                .subtract(const Duration(days: 1))
                .toIso8601String(),
            'reason': 'EXPIRED',
          },
          {
            'batch_id': 'wb-2',
            'ingredient_name': 'Bánh mì sandwich',
            'quantity': 200.0,
            'unit': 'GRAM',
            'expired_at': DateTime.now()
                .subtract(const Duration(days: 4))
                .toIso8601String(),
            'discarded_at': DateTime.now()
                .subtract(const Duration(days: 3))
                .toIso8601String(),
            'reason': 'SPOILED',
          },
          {
            'batch_id': 'wb-3',
            'ingredient_name': 'Sữa tươi thanh trùng',
            'quantity': 350.0,
            'unit': 'ML',
            'expired_at': DateTime.now()
                .subtract(const Duration(days: 5))
                .toIso8601String(),
            'discarded_at': DateTime.now()
                .subtract(const Duration(days: 5))
                .toIso8601String(),
            'reason': 'EXPIRED',
          },
        ],
      };
    }
    if (path == '/reports/efficiency') {
      final period = query?['period'] ?? 'month';
      return {
        'period': period,
        'efficiency_score': 86,
        'rating_level': 'EXCELLENT',
        'utilization_rate': 91.5,
        'waste_rate': 8.5,
        'trend_vs_previous_period': {
          'score_delta': 4.2,
          'waste_kg_delta': -0.35,
        },
        'insights': [
          {
            'type': 'POSITIVE',
            'title': 'Tận dụng thực phẩm cận hạn xuất sắc',
            'message':
                'Bạn đã sử dụng kịp thời 91.5% thực phẩm trước ngày hết hạn.',
          },
          {
            'type': 'RECOMMENDATION',
            'title': 'Ưu tiên chế biến rau lá xanh',
            'message':
                'Rau củ chiếm 58% lượng lãng phí. Nên ưu tiên đưa vào thực đơn trong 3 ngày đầu sau khi mua.',
          },
          {
            'type': 'POSITIVE',
            'title': 'Tiết kiệm hơn kỳ trước',
            'message':
                'Lượng thực phẩm lãng phí giảm 0.35 kg so với tháng trước. Giữ vững phong độ!',
          },
        ],
      };
    }
    return _clone(await _load(path));
  }

  @override
  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    await Future<void>.delayed(_latency);
    log.d('MOCK POST $path');
    if (path == '/mock/cooking/complete') {
      return _completeMockCooking(body as Map<String, dynamic>);
    }
    if (path == ApiPaths.recipeAvailability) {
      return _recipeAvailability(body as Map<String, dynamic>);
    }
    if (path == _inventoryBatchesPath) {
      return _createInventoryBatch(body as Map<String, dynamic>);
    }
    if (path == ApiPaths.mealPlanProposals) {
      if (body is Map<String, dynamic> && body['slot_choices'] == true) return _slotChoices(body);
      return {'status': 'UNKNOWN', 'items': <Object>[], 'warnings': ['MOCK_OPTIMIZER_UNAVAILABLE']};
    }
    if (path == ApiPaths.mealPlans) {
      return _createMealPlan(body as Map<String, dynamic>);
    }
    if (path.startsWith('${ApiPaths.mealPlans}/') && path.endsWith('/items')) {
      final planId = path.split('/')[2];
      return _createMealPlanItem(planId, body as Map<String, dynamic>);
    }
    if (path == ApiPaths.shoppingListsGenerate) {
      return _generateShoppingList(body as Map<String, dynamic>);
    }
    if (path == ApiPaths.shoppingListsPreview) {
      final request = body as Map<String, dynamic>;
      final active = _shoppingLists.lastWhereOrNull((l) => l['status'] == 'ACTIVE');
      return {'items': await _shoppingProjection(request['meal_plan_id'], request['meal_scope'],
          (active?['items'] as List? ?? []).cast<Map<String, dynamic>>())};
    }
    if (path.startsWith('/shopping-lists/') && path.endsWith('/items')) {
      final listId = path.split('/')[2];
      return _createShoppingListItem(listId, body as Map<String, dynamic>);
    }
    if (path == ApiPaths.favoriteMenus) {
      return _createFavoriteMenu(body as Map<String, dynamic>);
    }
    if (path.startsWith('${ApiPaths.favoriteMenus}/') &&
        path.endsWith('/items')) {
      final menuId = path.split('/')[2];
      return _addFavoriteMenuItem(menuId, body as Map<String, dynamic>);
    }
    if (path == ApiPaths.cookingPreview) {
      return _cookingPreview(body as Map<String, dynamic>);
    }
    if (path == ApiPaths.cookingSessions) {
      return _createCookingSession(body as Map<String, dynamic>);
    }
    if (path.startsWith('${ApiPaths.cookingSessions}/') && path.contains('/corrections/')) {
      final parts = path.split('/');
      final key = headers?['Idempotency-Key'];
      if (key == null || key.isEmpty) throw MockFixtureException('Missing correction key');
      return _correctCooking(parts[3], parts[5], body as Map<String, dynamic>, key);
    }
    if (path.startsWith('${ApiPaths.cookingSessions}/') &&
        path.endsWith('/complete')) {
      final sessionId = path.split('/')[3];
      return _completeCookingSession(sessionId, body as Map<String, dynamic>);
    }
    if (path.startsWith('${ApiPaths.cookingSessions}/') &&
        path.endsWith('/leftovers')) {
      final sessionId = path.split('/')[3];
      return _createLeftoverBatch(sessionId, body as Map<String, dynamic>);
    }
    final batchId = _inventoryBatchIdFromPath(path);
    if (batchId != null && path.endsWith('/adjustments')) {
      final b = body as Map<String, dynamic>;
      num? before;
      final res = await _mutateInventoryBatch(batchId, (batch) {
        before = batch['current_quantity'] as num;
        final delta = b['event_type'] == 'DISCARDED'
            ? -(batch['current_quantity'] as num)
            : (b['quantity_delta'] as num);
        final next = (batch['current_quantity'] as num) + delta;
        batch['current_quantity'] = next < 0 ? 0 : next;
        batch['status'] = next <= 0
            ? (b['event_type'] == 'DISCARDED' ? 'DISCARDED' : 'DEPLETED')
            : 'ACTIVE';
        return batch;
      });
      _recordLedger(
        batchId: batchId,
        eventType: b['event_type'] as String? ?? 'MANUAL_ADJUSTMENT',
        before: before ?? 0,
        after: res['current_quantity'] as num,
        unit: res['unit'],
        reason: b['reason'] as String?,
      );
      return res;
    }
    if (batchId != null && path.endsWith('/consume')) {
      final b = body as Map<String, dynamic>;
      num? before;
      final res = await _mutateInventoryBatch(batchId, (batch) {
        before = batch['current_quantity'] as num;
        final next =
            (batch['current_quantity'] as num) - (b['quantity'] as num);
        batch['current_quantity'] = next < 0 ? 0 : next;
        batch['status'] = next <= 0 ? 'DEPLETED' : 'ACTIVE';
        return batch;
      });
      _recordLedger(
        batchId: batchId,
        eventType: 'MANUAL_CONSUMPTION',
        before: before ?? 0,
        after: res['current_quantity'] as num,
        unit: res['unit'],
        reason: b['reason'] as String?,
      );
      return res;
    }
    if (batchId != null && path.endsWith('/move')) {
      final b = body as Map<String, dynamic>;
      final res = await _mutateInventoryBatch(
        batchId,
        (batch) => batch..['storage_mode'] = b['storage_mode'],
      );
      final q = res['current_quantity'] as num;
      _recordLedger(
        batchId: batchId,
        eventType: 'MOVED',
        before: q,
        after: q,
        unit: res['unit'],
        reason: b['reason'] as String?,
      );
      return res;
    }
    if (path.startsWith('/extractions/barcode')) {
      final uri = Uri.parse(path);
      final barcode = uri.queryParameters['barcode'] ?? '8934567890123';
      return {
        'request_id': 'req-barcode-mock',
        'status': 'SUCCEEDED',
        'provider': 'MOCK_BARCODE',
        'raw_text': 'Product found for barcode $barcode',
        'fields': {
          'barcode': barcode,
          'product_name': 'Sữa tươi tiệt trùng',
          'brand': 'Vinamilk',
          'category': 'Trứng và Sữa',
          'ingredient_name': 'Sữa tươi',
          'quantity': 1.0,
          'unit': 'LITER',
          'expires_at': null,
          'price': 35000.0,
          'currency': 'VND',
        },
        'confidence': {'product_name': 0.90},
        'warnings': <String>[],
        'persisted': false,
      };
    }
    if (path == ApiPaths.extractionText) {
      final text = ((body as Map<String, dynamic>)['text'] ?? '').toString();
      return {
        'request_id': 'req-text-mock',
        'status': 'PARTIAL',
        'provider': 'MOCK_SMART_PARSER',
        'raw_text': text,
        'fields': {
          'ingredient_name': text,
          'raw_name': text,
          'master_ingredient_id': null,
          'quantity': null,
          'unit': null,
          'packaged_at': null,
          'expires_at': null,
        },
        'confidence': <String, dynamic>{},
        'warnings': ['QUANTITY_NOT_EXTRACTED', 'CONFIDENCE_NOT_AVAILABLE'],
        'persisted': false,
      };
    }
    if (path == ApiPaths.freshnessPreview) {
      return _mockFreshnessResult(body as Map<String, dynamic>);
    }
    if (path.startsWith('/freshness/batches/') &&
        path.endsWith('/assessment')) {
      final result = _mockFreshnessResult(body as Map<String, dynamic>);
      if (result['tier'] == 'tier_4_spoiled') {
        await _mutateInventoryBatch(path.split('/')[3], (batch) {
          batch['freshcheck_spoiled_at'] = result['expires_at'];
          return batch;
        });
      }
      return {
        ...result,
        'assessment_id': 'mock-asm-${_autoId++}',
        'batch_id': path.split('/')[3],
      };
    }
    if (path.startsWith(ApiPaths.rating)) {
      return {
        'success': true,
        'message': 'Cảm ơn bạn đã gửi đánh giá và góp ý!',
      };
    }
    if (path == ApiPaths.recommendations && body is Map && body['alternative_to_recipe_id'] != null) {
      // Demo fixtures have no reviewed alternative for a blocked recipe.
      return {'analysis': {'is_mock': true}, 'items': []};
    }
    if (path == ApiPaths.recommendations) {
      final data = _clone(await _loadKey('recommendations')) as Map<String, dynamic>;
      final prefs = _mockProfile['preferences'] as Map<String, dynamic>? ?? const {};
      final diet = (prefs['diet'] ?? prefs['dietary_preference'])?.toString().trim().toLowerCase();
      final healthConditions = (prefs['health_conditions'] as List<dynamic>? ?? const [])
          .map((e) => e.toString().trim().toLowerCase())
          .toSet();
      if (diet == 'vegetarian' && data['items'] is List) {
        final animalPattern = RegExp(
          r'(thịt|gà|vịt|heo|lợn|bò|cá|tôm|cua|mực|trứng)',
          caseSensitive: false,
        );
        data['items'] = (data['items'] as List).where((item) {
          if (item is! Map) return false;
          final text = [
            item['recipe_name'],
            item['explanation'],
            ...(item['near_expiry_ingredients'] is List
                ? (item['near_expiry_ingredients'] as List)
                : const []),
          ].whereType<Object>().join(' ');
          return !animalPattern.hasMatch(text);
        }).toList();
      }
      if (data['items'] is List) {
        for (final raw in data['items'] as List) {
          if (raw is! Map<String, dynamic>) continue;
          final adaptations = <Map<String, dynamic>>[];
          if (diet == 'vegetarian') {
            adaptations.add({
              'condition': 'an_chay',
              'action': 'substitute',
              'ingredient_name': 'nước mắm / dầu hào',
              'guidance_vi': 'Thay nước mắm thường bằng nước mắm chay hoặc nước tương, dầu hào nấm.',
              'guidance_en': 'Substitute fish/oyster sauce with vegan fish sauce or mushroom sauce.',
            });
          }
          if (healthConditions.contains('nguoi_tieu_duong')) {
            adaptations.add({
              'condition': 'nguoi_tieu_duong',
              'action': 'reduce',
              'ingredient_name': 'đường',
              'guidance_vi': 'Giảm 50% lượng đường và hạn chế sữa đặc khi nêm nếm.',
              'guidance_en': 'Reduce added sugar by 50% and limit condensed milk.',
            });
          }
          if (healthConditions.contains('nguoi_cao_huyet_ap')) {
            adaptations.add({
              'condition': 'nguoi_cao_huyet_ap',
              'action': 'reduce',
              'ingredient_name': 'muối / nước mắm',
              'guidance_vi': 'Giảm 50% muối, nước mắm và hạt nêm để kiểm soát natri.',
              'guidance_en': 'Cut salt, fish sauce, and seasoning powder by 50% to control sodium.',
            });
          }
          if (healthConditions.contains('nguoi_soi_than')) {
            adaptations.add({
              'condition': 'nguoi_soi_than',
              'action': 'reduce',
              'ingredient_name': 'muối & thực phẩm giàu oxalat',
              'guidance_vi': 'Nêm nhạt, giảm muối và uống đủ nước khi dùng món này.',
              'guidance_en': 'Season lightly, reduce sodium, and stay well hydrated.',
            });
          }
          if (healthConditions.contains('nguoi_dau_da_day')) {
            adaptations.add({
              'condition': 'nguoi_dau_da_day',
              'action': 'omit',
              'ingredient_name': 'ớt / tiêu / vị chua gắt',
              'guidance_vi': 'Bỏ ớt, giảm tiêu và hạn chế giấm/chanh để êm dạ dày.',
              'guidance_en': 'Omit chili, reduce pepper, and go easy on vinegar/lime.',
            });
          }
          if (healthConditions.contains('nguoi_benh_gout')) {
            adaptations.add({
              'condition': 'nguoi_benh_gout',
              'action': 'note',
              'ingredient_name': 'đạm purin',
              'guidance_vi': 'Giữ khẩu phần đạm vừa phải và bổ sung rau xanh, nước lọc.',
              'guidance_en': 'Keep purine-rich protein moderate and pair with greens and water.',
            });
          }
          if (healthConditions.contains('an_kieng_keto_lowcarb')) {
            adaptations.add({
              'condition': 'an_kieng_keto_lowcarb',
              'action': 'reduce',
              'ingredient_name': 'tinh bột / bột năng',
              'guidance_vi': 'Giảm hoặc bỏ bột tạo sánh và ăn kèm rau xanh thay cơm trắng.',
              'guidance_en': 'Reduce or omit starch thickeners and serve with greens instead of white rice.',
            });
          }
          raw['personalization_tier'] = adaptations.isEmpty ? 'FIT' : 'ADAPTABLE';
          raw['adaptations'] = adaptations;
        }
      }
      return data;
    }
    final fixture = _postFixtureKey(path);
    if (fixture != null) return _clone(await _loadKey(fixture));
    return _echo(body);
  }

  @override
  Future<dynamic> put(String path, {Object? body}) async {
    await Future<void>.delayed(_latency);
    log.d('MOCK PUT $path');
    if (path.startsWith('${ApiPaths.shoppingLists}/') && path.endsWith('/selection')) {
      final cart = _findShoppingList(path.split('/')[2]);
      final request = body as Map<String, dynamic>;
      final ids = (request['item_ids'] as List).toSet();
      final action = request['action'];
      final lines = (cart['items'] as List).cast<Map<String, dynamic>>().where((i) => ids.contains(i['id'])).toList();
      final stock = await _inventoryItems();
      final purchases = request['purchases'] as Map?;
      if (action == 'transfer' && (purchases == null || purchases.length != ids.length ||
          ids.any((id) => purchases[id] is! Map))) {
        throw MockFixtureException('Missing per-item storage details');
      }
      if (lines.length != ids.length || lines.any((l) =>
          (l['missing_quantity'] as num) <= 0 || (action == 'transfer'
            ? l['is_checked'] != true && l['picked'] != true : l['is_checked'] == true))) {
        throw MockFixtureException('Shopping list changed');
      }
      if (action == 'remove') {
        if (lines.any((l) => l['is_generated'] == true || l['picked'] == true)) {
          throw MockFixtureException('Only unpurchased manual items can be removed');
        }
        (cart['items'] as List).removeWhere((l) => ids.contains(l['id']));
        return cart;
      }
      for (final line in lines) {
        if (action == 'transfer' && line['is_checked'] != true) {
          final quantity = (request['amounts'] as Map?)?[line['id']] ?? line['missing_quantity'];
          line['purchased_quantity'] = quantity;
          final id = 'mock-${_autoId++}';
          final purchase = purchases![line['id']] as Map<String,dynamic>;
          final enteredAt = DateTime.now().toUtc();
          stock.add({...purchase, 'id': id,
            'expires_at': purchase['expires_at'] ?? enteredAt.add(const Duration(days: 3)).toIso8601String(),
            'expiration_source': purchase['expiry_origin'] == 'custom' && purchase['expires_at'] != null ? 'USER_OVERRIDE' : 'ESTIMATED',
            'master_ingredient_id': line['master_ingredient_id'], 'custom_name': line['custom_name'],
            'ingredient_name': line['name'], 'initial_quantity': quantity,
            'current_quantity': quantity, 'unit': line['unit'], 'status': 'ACTIVE',
            'batch_type': 'RAW_INGREDIENT', 'source': 'MANUAL', 'created_at': enteredAt.toIso8601String()});
          line['is_checked'] = true;
          line['inventory_batch_id'] = id;
        }
        line['picked'] = action == 'pick';
      }
      return cart;
    }
    if (path == ApiPaths.activeShoppingList) {
      final active = _shoppingLists.reversed.firstWhereOrNull((l) => l['status'] == 'ACTIVE');
      final list = active ?? <String, dynamic>{
        'id': 'mock-list-${_autoId++}',
        'status': 'ACTIVE',
        'items': <Map<String, dynamic>>[],
      };
      if (active == null) _shoppingLists.add(list);
      final targets = CartTarget.totals([
        for (final t in (body as List? ?? []))
          CartTarget(t['name'], (t['quantity'] as num).toDouble(), MeasurementUnit.fromWire(t['unit'])),
      ]);
      for (final target in targets.values) {
        var delta = target.quantity;
        Map<String, dynamic>? editable;
        for (final line in (list['items'] as List).cast<Map<String, dynamic>>()) {
          if (line['is_checked'] == true) continue;
          final entry = CartTarget(line['custom_name'] ?? line['name'],
              (line['missing_quantity'] as num).toDouble(), MeasurementUnit.fromWire(line['unit']));
          if (entry.key != target.key) continue;
          delta -= entry.quantity;
          if (line['is_generated'] == false && line['picked'] != true) editable ??= line;
        }
        if (delta <= 1e-9) continue;
        if (editable == null) {
          _createShoppingListItem(list['id'], {...target.toJson(), 'custom_name': target.name, 'quantity': delta});
        } else {
          final increment = delta / CartTarget.factor(MeasurementUnit.fromWire(editable['unit']));
          editable['missing_quantity'] = (editable['missing_quantity'] as num) + increment;
          editable['required_quantity'] = (editable['required_quantity'] as num) + increment;
        }
      }
      return list;
    }
    if (path.startsWith('/recipes/') && path.endsWith('/favorite')) {
      final recipeId = path.split('/')[2];
      _favoriteRecipeIds.add(recipeId);
      return {'recipe_id': recipeId, 'is_favorite': true};
    }
    return _echo(body);
  }

  @override
  Future<dynamic> patch(
    String path, {
    Object? body,
    Map<String, String>? headers,
  }) async {
    await Future<void>.delayed(_latency);
    log.d('MOCK PATCH $path');
    if (path == ApiPaths.conditionalProfile) {
      final request = Map<String, dynamic>.from(body! as Map);
      if (request['expected_user_id'] != _mockProfile['user_id']) {
        throw const AppException('Wrong account', statusCode: 403);
      }
      final expected = Map<String, dynamic>.from(request['expected_preferences'] as Map);
      final patch = Map<String, dynamic>.from(request['preferences'] as Map);
      if (patch.containsKey('allergies')) {
        const valid = {'shellfish', 'fish', 'peanut', 'egg', 'dairy', 'soy', 'gluten', 'sesame'};
        final allergies = patch['allergies'];
        if (allergies is! List || allergies.any((item) => item is! String || !valid.contains(item.trim().toLowerCase()))) {
          throw const AppException('Invalid allergies', statusCode: 422);
        }
      }
      final current = _mockProfile['preferences'] as Map<String, dynamic>;
      const equality = DeepCollectionEquality();
      final keys = <String>{...patch.keys, 'diet', 'dietary_preference',
        'health_conditions', 'allergies', 'disliked_ingredients'};
      bool equalKey(Map<String, dynamic> a, Map<String, dynamic> b, String key) =>
          a.containsKey(key) == b.containsKey(key) && equality.equals(a[key], b[key]);
      final unchanged = keys.every((key) => equalKey(expected, current, key));
      final replay = patch.keys.every((key) => equalKey(patch, current, key)) &&
          keys.where((key) => !patch.containsKey(key))
              .every((key) => equalKey(expected, current, key));
      if (!unchanged && !replay) {
        throw const AppException('Conflicting preferences', statusCode: 409);
      }
      current.addAll(_clone(patch) as Map<String, dynamic>);
      return _clone(_mockProfile);
    }
    if (path == ApiPaths.profile) {
      final request = Map<String, dynamic>.from(body! as Map);
      if (request['expected_user_id'] != null &&
          request['expected_user_id'] != _mockProfile['user_id']) {
        throw const AppException('Wrong account', statusCode: 403);
      }
      if (request.containsKey('name')) _mockProfile['name'] = request['name'];
      if (request['preferences'] is Map) {
        (_mockProfile['preferences'] as Map<String, dynamic>)
            .addAll(Map<String, dynamic>.from(request['preferences'] as Map));
      }
      return _clone(_mockProfile);
    }
    if (path == ApiPaths.notificationPreferences) {
      if (body is Map) {
        _notificationPreferences.addAll(Map<String, Object?>.from(body));
      }
      return Map<String, dynamic>.from(_notificationPreferences);
    }
    if (path.startsWith('${ApiPaths.favoriteMenus}/')) {
      final menuId = path.substring('${ApiPaths.favoriteMenus}/'.length);
      return _updateFavoriteMenu(menuId, body! as Map<String, dynamic>);
    }
    final batchId = _inventoryBatchIdFromPath(path);
    if (batchId != null) {
      final b = Map<String, dynamic>.from(body! as Map)..remove('reason');
      return _mutateInventoryBatch(batchId, (batch) => batch..addAll(b));
    }
    final itemMatch = _mealPlanItemPath.firstMatch(path);
    if (itemMatch != null) {
      return _updateMealPlanItem(
        itemMatch.group(1)!,
        itemMatch.group(2)!,
        body! as Map<String, dynamic>,
      );
    }
    final shoppingItemMatch = _shoppingListItemPath.firstMatch(path);
    if (shoppingItemMatch != null) {
      return _updateShoppingListItem(
        shoppingItemMatch.group(1)!,
        shoppingItemMatch.group(2)!,
        body! as Map<String, dynamic>,
      );
    }
    return _echo(body);
  }

  @override
  Future<dynamic> delete(
    String path, {
    Object? body,
    Map<String, String>? headers,
  }) async {
    await Future<void>.delayed(_latency);
    log.d('MOCK DELETE $path');
    if (path.startsWith('/recipes/') && path.endsWith('/favorite')) {
      final recipeId = path.split('/')[2];
      _favoriteRecipeIds.remove(recipeId);
      return null;
    }
    if (path.startsWith('${ApiPaths.favoriteMenus}/') &&
        path.contains('/items/')) {
      final parts = path.split('/');
      final menuId = parts[2];
      final itemId = parts[4];
      _deleteFavoriteMenuItem(menuId, itemId);
      return null;
    }
    if (path.startsWith('${ApiPaths.favoriteMenus}/')) {
      final menuId = path.substring('${ApiPaths.favoriteMenus}/'.length);
      _deleteFavoriteMenu(menuId);
      return null;
    }
    final batchId = _inventoryBatchIdFromPath(path);
    if (batchId != null) {
      await _mutateInventoryBatch(
        batchId,
        (batch) => batch
          ..['status'] = 'ARCHIVED'
          ..['archived_at'] = DateTime.now().toIso8601String(),
      );
      return null;
    }
    final itemMatch = _mealPlanItemPath.firstMatch(path);
    if (itemMatch != null) {
      _deleteMealPlanItem(itemMatch.group(1)!, itemMatch.group(2)!);
      return null;
    }
    final shoppingItemMatch = _shoppingListItemPath.firstMatch(path);
    if (shoppingItemMatch != null) {
      _deleteShoppingListItem(
        shoppingItemMatch.group(1)!,
        shoppingItemMatch.group(2)!,
      );
    }
    return null;
  }

  @override
  Future<dynamic> postMultipart(
    String path, {
    Map<String, dynamic> fields = const {},
    List<UploadFile> files = const [],
    Duration? receiveTimeout,
  }) async {
    if (path == ApiPaths.extractionPhotoIngredients) {
      throw const MockFixtureException(
        'Ingredient photo extraction is unavailable in mock mode.',
      );
    }
    await Future<void>.delayed(_latency * 2);
    log.d('MOCK MULTIPART $path (${files.length} file)');
    // Scan endpoints return a canned ScanJob fixture in M4.
    return _clone(await _load(path));
  }
}
