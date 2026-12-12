// Đăng nhập tài khoản test trong setup() và tự refresh access token (TTL 15 phút).
import encoding from 'k6/encoding';
import exec from 'k6/execution';
import { PASSWORD, userCount } from './config.js';
import { request } from './http.js';

/** Số điện thoại của tài khoản test thứ n (1-based), khớp với seed_loadtest.sql. */
export function testPhone(n) {
  return `+8490099${String(n).padStart(4, '0')}`;
}

/** Đăng nhập một tài khoản. Trả về {access, refresh} hoặc null nếu thất bại. */
export function login(phone, phase = 'main') {
  const { ok, json } = request('POST', '/auth/login', {
    name: 'POST /auth/login',
    kind: 'auth',
    phase,
    body: { phone, password: PASSWORD },
  });
  if (!ok || !json) return null;
  return { access: json.access_token, refresh: json.refresh_token };
}

/**
 * Đăng nhập N tài khoản đầu tiên (N = -e USERS hoặc defaultCount), tuần tự để
 * không làm quá tải server (mỗi lần Argon2 tốn ~64 MB RAM). Dùng trong setup().
 * Request ở đây có tag phase=setup nên KHÔNG tính vào SLO.
 */
export function loginAll(defaultCount = 50) {
  const total = userCount(defaultCount);
  const sessions = [];
  for (let n = 1; n <= total; n += 1) {
    const phone = testPhone(n);
    const session = login(phone, 'setup');
    if (session) sessions.push({ phone, ...session });
  }
  if (sessions.length === 0) {
    throw new Error(
      'Không đăng nhập được tài khoản test nào. Kiểm tra BASE_URL, đã chạy seed_loadtest.sql chưa, và PASSWORD.',
    );
  }
  if (sessions.length < total) {
    console.warn(`Chỉ đăng nhập được ${sessions.length}/${total} tài khoản.`);
  }
  return { sessions };
}

/** Thu hồi session đã tạo trong setup() để bảng auth_sessions không phình ra. */
export function logoutAll(data) {
  for (const s of data.sessions) {
    request('POST', '/auth/logout', {
      name: 'POST /auth/logout',
      kind: 'auth',
      phase: 'teardown',
      token: s.access,
      body: { refresh_token: s.refresh },
      expect: [204, 200, 401],
    });
  }
}

function jwtExp(token) {
  try {
    const payload = JSON.parse(encoding.b64decode(token.split('.')[1], 'rawurl', 's'));
    return payload.exp || 0;
  } catch (_) {
    return 0;
  }
}

// Mỗi VU giữ bản sao token của riêng nó (state theo VU, không chia sẻ giữa các VU).
const cache = {};

/**
 * Phân vùng tài khoản cho từng loại journey trong S7, tránh hai journey
 * khác nhau thao tác trên cùng một shopping list / meal plan của một user.
 * Giá trị là [bắt đầu, kết thúc) theo tỉ lệ trên tổng số tài khoản.
 */
export const POOLS = {
  all: [0, 1],
  browse: [0, 0.25],
  inventory: [0.25, 0.55],
  shopping: [0.55, 0.75],
  recommend: [0.75, 0.85],
  mealplan: [0.85, 0.95],
  notification: [0.95, 1],
};

/**
 * Trả về {index, phone, token} của tài khoản dành cho VU hiện tại trong pool.
 * Token được refresh tự động khi còn dưới 2 phút.
 */
export function userFor(data, pool = 'all') {
  const total = data.sessions.length;
  const [from, to] = POOLS[pool];
  const start = Math.floor(from * total);
  const size = Math.max(1, Math.floor(to * total) - start);
  const index = Math.min(total - 1, start + ((exec.vu.idInTest - 1) % size));

  let s = cache[index];
  if (!s) {
    s = { ...data.sessions[index] };
    cache[index] = s;
  }

  const now = Date.now() / 1000;
  if (jwtExp(s.access) - now < 120) {
    const { ok, json } = request('POST', '/auth/token/refresh', {
      name: 'POST /auth/token/refresh',
      kind: 'auth',
      phase: 'token_refresh',
      body: { refresh_token: s.refresh },
    });
    if (ok && json) {
      s.access = json.access_token;
    } else {
      const fresh = login(s.phone, 'token_refresh');
      if (fresh) Object.assign(s, fresh);
    }
  }
  return { index, phone: s.phone, token: s.access };
}
