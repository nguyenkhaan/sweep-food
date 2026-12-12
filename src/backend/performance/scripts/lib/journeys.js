// Các hành trình người dùng (kịch bản). Mỗi hàm là MỘT vòng lặp của một VU.
// Dùng chung cho script đơn lẻ (S2–S6, S8) và script tải tổng hợp S7.
import { group, sleep } from 'k6';
import { userFor } from './auth.js';
import { between, isoInDays, pick, request, todayVN } from './http.js';
import { INGREDIENT_QUERIES, PANTRIES, RECIPE_QUERIES, SHOPPING_CUSTOM_ITEMS } from './data.js';

// Danh sách endpoint (tag `name`) của từng journey. Dùng để sinh threshold
// theo từng endpoint, nhờ đó file kết quả có p95/p99 riêng cho mỗi endpoint.
export const ENDPOINTS = {
  health: ['GET /health/liveness'],
  auth: ['POST /auth/login', 'POST /auth/token/refresh', 'POST /auth/logout'],
  recommend: ['POST /recommendations'],
  browse: [
    'GET /recipes',
    'GET /recipes?q=',
    'GET /recipes/{id}',
    'GET /ingredients?q=',
    'PUT /recipes/{id}/favorite',
    'GET /favorite-recipes',
    'DELETE /recipes/{id}/favorite',
  ],
  inventory: [
    'GET /inventory/summary',
    'GET /inventory/batches',
    'POST /inventory/batches',
    'GET /inventory/batches/{id}',
    'POST /inventory/batches/{id}/consume',
    'PATCH /inventory/batches/{id}',
    'GET /inventory/ledger',
    'GET /inventory/waste',
    'DELETE /inventory/batches/{id}',
  ],
  shopping: [
    'PUT /shopping-lists/active',
    'POST /shopping-lists/{id}/items',
    'PATCH /shopping-lists/{id}/items/{id}',
    'PUT /shopping-lists/{id}/selection',
    'GET /shopping-lists/active',
    'DELETE /shopping-lists/{id}/items/{id}',
  ],
  mealplan: [
    'POST /recommendations',
    'POST /meal-plans/proposals',
    'POST /meal-plans',
    'POST /meal-plans/{id}/items',
    'POST /shopping-lists/generate',
    'POST /cooking/recipe-availability',
    'POST /cooking/preview',
    'POST /cooking/sessions',
    'POST /cooking/sessions/{id}/complete',
    'GET /cooking/history',
  ],
  notification: [
    'GET /users/me',
    'GET /notifications',
    'PATCH /notifications/{id}',
    'GET /inventory/summary',
    'GET /inventory/batches',
  ],
};

// Think time: thời gian người dùng đọc màn hình giữa hai thao tác.
// Đặt THINK=0 để bỏ think time (chỉ dùng khi debug).
const THINK = __ENV.THINK === undefined ? 1 : parseFloat(__ENV.THINK);
function think(min, max) {
  if (THINK > 0) sleep(between(min, max) * THINK);
}

// ---------------------------------------------------------------------------
// S0. Health
// ---------------------------------------------------------------------------
export function health() {
  request('GET', '/health/liveness', { name: 'GET /health/liveness', kind: 'health' });
}

// ---------------------------------------------------------------------------
// S1. Đăng nhập → refresh token → đăng xuất
// ---------------------------------------------------------------------------
export function authFlow(phone, password) {
  group('auth', () => {
    const login = request('POST', '/auth/login', {
      name: 'POST /auth/login',
      kind: 'auth',
      body: { phone, password },
    });
    if (!login.json) return;
    const { access_token: access, refresh_token: refresh } = login.json;

    request('POST', '/auth/token/refresh', {
      name: 'POST /auth/token/refresh',
      kind: 'auth',
      body: { refresh_token: refresh },
    });

    // Đăng xuất để không tích lũy session (không thuộc phạm vi đo nhưng vẫn ghi nhận).
    request('POST', '/auth/logout', {
      name: 'POST /auth/logout',
      kind: 'write',
      token: access,
      body: { refresh_token: refresh },
      expect: [204, 200],
    });
  });
}

// ---------------------------------------------------------------------------
// S2. Gợi ý món ăn
// ---------------------------------------------------------------------------
export function recommend(data, pool = 'all') {
  const { token } = userFor(data, pool);
  group('recommendation', () => {
    const { json } = request('POST', '/recommendations', {
      name: 'POST /recommendations',
      kind: 'heavy',
      token,
      timeout: '120s',
      body: {
        items: pick(PANTRIES),
        household_size: pick([2, 3, 4]),
        scenario_type: 'custom',
      },
    });
    return json;
  });
  think(2, 4);
}

// ---------------------------------------------------------------------------
// S3. Khám phá công thức
// ---------------------------------------------------------------------------
export function browseRecipes(data, pool = 'all') {
  const { token } = userFor(data, pool);
  group('browse_recipes', () => {
    const useSearch = Math.random() < 0.4;
    const query = useSearch
      ? `?q=${encodeURIComponent(pick(RECIPE_QUERIES))}&page=1&per_page=20`
      : `?page=${1 + Math.floor(Math.random() * 5)}&per_page=20`;
    const list = request('GET', `/recipes${query}`, {
      name: useSearch ? 'GET /recipes?q=' : 'GET /recipes',
      kind: 'read',
      token,
    });
    think(2, 4);

    const recipe = pick(list.json && list.json.items);
    if (recipe) {
      request('GET', `/recipes/${recipe.id}`, {
        name: 'GET /recipes/{id}',
        kind: 'read',
        token,
      });
      think(3, 6);
    }

    request('GET', `/ingredients?q=${encodeURIComponent(pick(INGREDIENT_QUERIES))}&per_page=20`, {
      name: 'GET /ingredients?q=',
      kind: 'read',
      token,
    });
    think(1, 3);

    if (recipe && Math.random() < 0.3) {
      request('PUT', `/recipes/${recipe.id}/favorite`, {
        name: 'PUT /recipes/{id}/favorite',
        kind: 'write',
        token,
      });
      request('GET', '/favorite-recipes?limit=20', {
        name: 'GET /favorite-recipes',
        kind: 'read',
        token,
      });
      // Bỏ yêu thích một nửa số lần để số favorite không tăng mãi.
      if (Math.random() < 0.5) {
        request('DELETE', `/recipes/${recipe.id}/favorite`, {
          name: 'DELETE /recipes/{id}/favorite',
          kind: 'write',
          token,
          expect: [204],
        });
      }
    }
  });
  think(1, 2);
}

// ---------------------------------------------------------------------------
// S4. Quản lý tủ bếp
// ---------------------------------------------------------------------------
export function manageInventory(data, pool = 'all') {
  const { token } = userFor(data, pool);
  group('inventory', () => {
    request('GET', '/inventory/summary', {
      name: 'GET /inventory/summary',
      kind: 'read',
      token,
    });
    const list = request('GET', '/inventory/batches?status=ACTIVE&per_page=20', {
      name: 'GET /inventory/batches',
      kind: 'read',
      token,
    });
    think(2, 4);

    // Thêm một lô mới cùng nguyên liệu/đơn vị với một lô sẵn có (đảm bảo hợp lệ).
    const sample = pick(list.json && list.json.items.filter((b) => b.master_ingredient_id));
    const quantity = 500;
    const createBody = sample
      ? {
          master_ingredient_id: sample.master_ingredient_id,
          quantity,
          unit: sample.unit,
          storage_mode: sample.storage_mode,
          expires_at: isoInDays(5),
          note: 'k6-loadtest',
        }
      : {
          custom_name: 'k6 nguyên liệu thử',
          quantity,
          unit: 'GRAM',
          storage_mode: 'REFRIGERATED',
          expires_at: isoInDays(5),
          note: 'k6-loadtest',
        };
    const created = request('POST', '/inventory/batches', {
      name: 'POST /inventory/batches',
      kind: 'write',
      token,
      idempotent: true,
      expect: [201],
      body: createBody,
    });
    const batch = created.json;
    if (!batch) return;

    request('GET', `/inventory/batches/${batch.id}`, {
      name: 'GET /inventory/batches/{id}',
      kind: 'read',
      token,
    });
    think(1, 3);

    request('POST', `/inventory/batches/${batch.id}/consume`, {
      name: 'POST /inventory/batches/{id}/consume',
      kind: 'write',
      token,
      idempotent: true,
      body: { quantity: quantity * 0.3, reason: 'k6-loadtest' },
    });

    if (Math.random() < 0.2) {
      request('PATCH', `/inventory/batches/${batch.id}`, {
        name: 'PATCH /inventory/batches/{id}',
        kind: 'write',
        token,
        idempotent: true,
        body: { note: 'k6-loadtest updated', reason: 'k6-loadtest' },
      });
    }

    if (Math.random() < 0.2) {
      request('GET', '/inventory/ledger?per_page=20', {
        name: 'GET /inventory/ledger',
        kind: 'read',
        token,
      });
      request('GET', '/inventory/waste?limit=20', {
        name: 'GET /inventory/waste',
        kind: 'read',
        token,
      });
    }
    think(1, 2);

    // Dọn: lưu trữ (archive) lô vừa tạo để tồn kho không phình ra.
    request('DELETE', `/inventory/batches/${batch.id}`, {
      name: 'DELETE /inventory/batches/{id}',
      kind: 'write',
      token,
      idempotent: true,
      headers: { 'X-Reason': 'k6-loadtest cleanup' },
      expect: [204],
    });
  });
  think(1, 2);
}

// ---------------------------------------------------------------------------
// S5. Đi chợ
// ---------------------------------------------------------------------------
export function goShopping(data, pool = 'all') {
  const { token } = userFor(data, pool);
  group('shopping', () => {
    const active = request('PUT', '/shopping-lists/active', {
      name: 'PUT /shopping-lists/active',
      kind: 'write',
      token,
    });
    const list = active.json;
    if (!list) return;
    think(1, 3);

    const itemIds = [];
    const count = 3 + Math.floor(Math.random() * 3);
    for (let i = 0; i < count; i += 1) {
      const added = request('POST', `/shopping-lists/${list.id}/items`, {
        name: 'POST /shopping-lists/{id}/items',
        kind: 'write',
        token,
        idempotent: true,
        expect: [201, 200],
        body: { custom_name: pick(SHOPPING_CUSTOM_ITEMS), quantity: 1, unit: 'PIECE' },
      });
      if (added.json) itemIds.push(added.json.id);
      think(0.5, 1.5);
    }
    if (itemIds.length === 0) return;

    // Sửa số lượng một món.
    request('PATCH', `/shopping-lists/${list.id}/items/${itemIds[0]}`, {
      name: 'PATCH /shopping-lists/{id}/items/{id}',
      kind: 'write',
      token,
      idempotent: true,
      body: { quantity: 2 },
    });

    // Đánh dấu đã chọn trong siêu thị, rồi bỏ chọn.
    request('PUT', `/shopping-lists/${list.id}/selection`, {
      name: 'PUT /shopping-lists/{id}/selection',
      kind: 'write',
      token,
      body: { action: 'pick', item_ids: itemIds },
    });
    think(1, 2);
    request('PUT', `/shopping-lists/${list.id}/selection`, {
      name: 'PUT /shopping-lists/{id}/selection',
      kind: 'write',
      token,
      body: { action: 'unpick', item_ids: itemIds },
    });

    request('GET', '/shopping-lists/active', {
      name: 'GET /shopping-lists/active',
      kind: 'read',
      token,
    });

    // Dọn: xóa các món vừa thêm.
    for (const id of itemIds) {
      request('DELETE', `/shopping-lists/${list.id}/items/${id}`, {
        name: 'DELETE /shopping-lists/{id}/items/{id}',
        kind: 'write',
        token,
        idempotent: true,
        expect: [204, 200],
      });
    }
  });
  think(1, 2);
}

// ---------------------------------------------------------------------------
// S6. Lên thực đơn → đi chợ → nấu ăn
// ---------------------------------------------------------------------------
export function planAndCook(data, pool = 'all') {
  const { token } = userFor(data, pool);
  const today = todayVN();
  group('meal_plan_cooking', () => {
    const rec = request('POST', '/recommendations', {
      name: 'POST /recommendations',
      kind: 'heavy',
      token,
      timeout: '120s',
      body: { items: pick(PANTRIES), household_size: 2, scenario_type: 'custom' },
    });
    think(2, 4);

    const proposal = request('POST', '/meal-plans/proposals', {
      name: 'POST /meal-plans/proposals',
      kind: 'heavy',
      token,
      timeout: '120s',
      body: { starts_on: today, days: 1, slots: ['DINNER'], servings: 2 },
    });
    think(2, 4);

    const recipeId =
      (proposal.json && proposal.json.items.length > 0 && proposal.json.items[0].recipe_id) ||
      (rec.json && rec.json.items.length > 0 && rec.json.items[0].recipe_id);
    if (!recipeId) return;

    const plan = request('POST', '/meal-plans', {
      name: 'POST /meal-plans',
      kind: 'write',
      token,
      expect: [201],
      body: { name: 'k6-loadtest plan', starts_on: today, ends_on: today },
    });
    if (!plan.json) return;

    const mealItem = request('POST', `/meal-plans/${plan.json.id}/items`, {
      name: 'POST /meal-plans/{id}/items',
      kind: 'write',
      token,
      expect: [201],
      body: { recipe_id: recipeId, planned_for: today, meal_slot: 'DINNER', servings: 2 },
    });
    if (!mealItem.json) return;
    think(1, 3);

    request('POST', '/shopping-lists/generate', {
      name: 'POST /shopping-lists/generate',
      kind: 'write',
      token,
      idempotent: true,
      expect: [201, 200],
      body: { meal_plan_id: plan.json.id },
    });
    think(2, 4);

    request('POST', '/cooking/recipe-availability', {
      name: 'POST /cooking/recipe-availability',
      kind: 'read',
      token,
      body: { recipe_id: recipeId, servings: 2 },
    });
    const preview = request('POST', '/cooking/preview', {
      name: 'POST /cooking/preview',
      kind: 'read',
      token,
      body: { meal_plan_item_id: mealItem.json.id },
    });
    think(3, 6);

    const session = request('POST', '/cooking/sessions', {
      name: 'POST /cooking/sessions',
      kind: 'write',
      token,
      expect: [201],
      body: { meal_plan_item_id: mealItem.json.id },
    });
    if (!session.json) return;
    think(2, 4);

    // Người dùng xác nhận đã dùng đúng các lô mà preview đề xuất (CUSTOM + số lượng),
    // nhờ đó luôn đi qua nhánh khóa lô FEFO + ghi ledger kể cả khi công thức thiếu
    // vài nguyên liệu. Mỗi lô chỉ được xuất hiện một lần trong request.
    const seen = {};
    const consumptions = ((preview.json && preview.json.proposed_deductions) || [])
      .filter((d) => (seen[d.batch_id] ? false : (seen[d.batch_id] = true)))
      .map((d) => ({
        recipe_ingredient_id: d.recipe_ingredient_id,
        inventory_batch_id: d.batch_id,
        quantity: d.quantity,
      }));
    request('POST', `/cooking/sessions/${session.json.id}/complete`, {
      name: 'POST /cooking/sessions/{id}/complete',
      kind: 'write',
      token,
      idempotent: true,
      body: { consumption_mode: 'CUSTOM', consumptions },
    });

    request('GET', '/cooking/history', {
      name: 'GET /cooking/history',
      kind: 'read',
      token,
    });
  });
  think(1, 2);
}

// ---------------------------------------------------------------------------
// S8. Mở app sau push notification
// ---------------------------------------------------------------------------
export function openFromNotification(data, pool = 'all') {
  const { token } = userFor(data, pool);
  group('open_from_notification', () => {
    request('GET', '/users/me', { name: 'GET /users/me', kind: 'read', token });
    const list = request('GET', '/notifications?limit=20', {
      name: 'GET /notifications',
      kind: 'read',
      token,
    });
    const unread = pick(list.json && list.json.items.filter((n) => n.status === 'UNREAD'));
    if (unread) {
      request('PATCH', `/notifications/${unread.notification_id}`, {
        name: 'PATCH /notifications/{id}',
        kind: 'write',
        token,
        body: { status: 'READ' },
      });
    }
    request('GET', '/inventory/summary', { name: 'GET /inventory/summary', kind: 'read', token });
    request('GET', '/inventory/batches?status=ACTIVE&per_page=20', {
      name: 'GET /inventory/batches',
      kind: 'read',
      token,
    });
  });
  think(1, 3);
}
