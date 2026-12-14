// S7. Tải tổng hợp giống production — KỊCH BẢN CHÍNH.
// Sáu journey chạy song song theo tỉ lệ traffic, mỗi journey dùng một nhóm tài khoản riêng.
//
// Profile: smoke | load | stress | spike | soak | breakpoint
//
// Đơn vị tải là "journey/giây" (một lượt người dùng đi hết một luồng, ~5–12 request).
//   -e NORMAL_RATE=2      tải bình thường (mặc định 2 journey/s ≈ 10–15 RPS)
//   -e SOAK_DURATION=2h   thời lượng giữ tải của soak
//   -e USERS=200          nên đăng nhập đủ 200 tài khoản để mỗi nhóm có nhiều người dùng
//
// Sau khi chạy breakpoint: tìm mức journey/s cuối cùng còn đạt SLO (MAX), rồi chạy soak với
// NORMAL_RATE = 0.6 × MAX.
import { loginAll, logoutAll } from './lib/auth.js';
import {
  endpointMetrics,
  NORMAL_RATE,
  pickProfile,
  PROFILE,
  SOAK_DURATION,
  SUMMARY_TREND_STATS,
  thresholdsFor,
} from './lib/config.js';
import {
  browseRecipes,
  ENDPOINTS,
  goShopping,
  manageInventory,
  openFromNotification,
  planAndCook,
  recommend,
} from './lib/journeys.js';
import { makeHandleSummary } from './lib/summary.js';

// Tỉ lệ traffic (LOAD_TEST_PLAN.md mục S7) và thời lượng ước tính của một journey (giây,
// gồm cả think time) — dùng để tính số VU cần cấp phát.
const MIX = {
  inventory: { weight: 0.35, fn: 'runInventory', journeySeconds: 20 },
  browse: { weight: 0.25, fn: 'runBrowse', journeySeconds: 18 },
  shopping: { weight: 0.2, fn: 'runShopping', journeySeconds: 20 },
  recommend: { weight: 0.1, fn: 'runRecommend', journeySeconds: 8 },
  mealplan: { weight: 0.05, fn: 'runMealPlan', journeySeconds: 40 },
  notification: { weight: 0.05, fn: 'runNotification', journeySeconds: 5 },
};

// Hình dạng tải, tính theo bội số của NORMAL_RATE.
const SHAPES = {
  load: [
    { x: 1, duration: '2m' },
    { x: 1, duration: '15m' },
    { x: 0, duration: '1m' },
  ],
  stress: [
    { x: 1, duration: '2m' },
    { x: 1, duration: '5m' },
    { x: 2, duration: '1m' },
    { x: 2, duration: '5m' },
    { x: 3, duration: '1m' },
    { x: 3, duration: '5m' },
    { x: 0, duration: '2m' },
  ],
  spike: [
    { x: 1, duration: '2m' },
    { x: 1, duration: '3m' },
    { x: 5, duration: '10s' }, // tăng vọt ×5
    { x: 5, duration: '1m' },
    { x: 1, duration: '10s' },
    { x: 1, duration: '3m' }, // quan sát hồi phục
  ],
  soak: [
    { x: 1, duration: '2m' },
    { x: 1, duration: SOAK_DURATION },
    { x: 0, duration: '1m' },
  ],
  breakpoint: [{ x: 20, duration: '20m' }], // tăng tuyến tính tới ×20, dừng khi vượt SLO
};

function buildScenarios() {
  const scenarios = {};
  if (PROFILE === 'smoke') {
    for (const [name, mix] of Object.entries(MIX)) {
      scenarios[name] = {
        executor: 'per-vu-iterations',
        vus: 1,
        iterations: 2,
        maxDuration: '5m',
        exec: mix.fn,
      };
    }
    return scenarios;
  }

  const shape = pickProfile(SHAPES, 's7_mixed');
  const peakX = Math.max(...shape.map((s) => s.x));
  for (const [name, mix] of Object.entries(MIX)) {
    // Tính theo journey/phút để tỉ lệ nhỏ (ví dụ 0.1 journey/s) vẫn là số nguyên.
    const perMinute = NORMAL_RATE * mix.weight * 60;
    const peakPerSecond = (perMinute * peakX) / 60;
    const maxVUs = Math.max(5, Math.ceil(peakPerSecond * mix.journeySeconds * 2));
    scenarios[name] = {
      executor: 'ramping-arrival-rate',
      startRate: PROFILE === 'breakpoint' ? Math.max(1, Math.round(perMinute * 0.5)) : 0,
      timeUnit: '1m',
      preAllocatedVUs: Math.max(2, Math.ceil(maxVUs / 4)),
      maxVUs,
      stages: shape.map((s) => ({ target: Math.round(perMinute * s.x), duration: s.duration })),
      exec: mix.fn,
    };
  }
  return scenarios;
}

const ALL_ENDPOINTS = Object.values(ENDPOINTS)
  .flat()
  .filter((n) => !n.startsWith('POST /auth/') && n !== 'GET /health/liveness');

export const options = {
  setupTimeout: '15m',
  teardownTimeout: '15m',
  scenarios: buildScenarios(),
  thresholds: { ...thresholdsFor(['read', 'write', 'heavy']), ...endpointMetrics(ALL_ENDPOINTS) },
  summaryTrendStats: SUMMARY_TREND_STATS,
};

export function setup() {
  return loginAll(200);
}

export function runInventory(data) {
  manageInventory(data, 'inventory');
}
export function runBrowse(data) {
  browseRecipes(data, 'browse');
}
export function runShopping(data) {
  goShopping(data, 'shopping');
}
export function runRecommend(data) {
  recommend(data, 'recommend');
}
export function runMealPlan(data) {
  planAndCook(data, 'mealplan');
}
export function runNotification(data) {
  openFromNotification(data, 'notification');
}

export function teardown(data) {
  logoutAll(data);
}

export const handleSummary = makeHandleSummary('s7_mixed');
