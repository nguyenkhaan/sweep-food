// S1. Đăng nhập → refresh token → đăng xuất.
// Mỗi vòng lặp = 3 request và 4 lần tính Argon2 (so khớp mật khẩu, băm refresh token,
// so khớp refresh token khi refresh và khi logout) → rất tốn CPU và RAM (~64 MB/lần).
// Profile: smoke | load | spike | breakpoint
// Tham số: -e RATE=<vòng lặp/giây> cho profile load (mặc định 1).
import exec from 'k6/execution';
import { endpointMetrics, PASSWORD, pickProfile, SUMMARY_TREND_STATS, thresholdsFor } from './lib/config.js';
import { testPhone } from './lib/auth.js';
import { authFlow, ENDPOINTS } from './lib/journeys.js';
import { makeHandleSummary } from './lib/summary.js';

const RATE = parseInt(__ENV.RATE || '1', 10);

const PROFILES = {
  smoke: { executor: 'per-vu-iterations', vus: 1, iterations: 5, maxDuration: '2m' },
  load: {
    executor: 'constant-arrival-rate',
    rate: RATE,
    timeUnit: '1s',
    duration: '5m',
    preAllocatedVUs: 10,
    maxVUs: 60,
  },
  spike: {
    executor: 'ramping-arrival-rate',
    startRate: 1,
    timeUnit: '1s',
    preAllocatedVUs: 20,
    maxVUs: 200,
    stages: [
      { target: 1, duration: '30s' }, // nền
      { target: 20, duration: '10s' }, // tăng vọt
      { target: 20, duration: '30s' }, // giữ đỉnh
      { target: 1, duration: '10s' }, // giảm
      { target: 1, duration: '1m' }, // quan sát hồi phục
    ],
  },
  breakpoint: {
    executor: 'ramping-arrival-rate',
    startRate: 1,
    timeUnit: '1s',
    preAllocatedVUs: 20,
    maxVUs: 300,
    stages: [{ target: 30, duration: '10m' }],
  },
};

export const options = {
  scenarios: { auth: { ...pickProfile(PROFILES, 's1_auth'), exec: 'run' } },
  thresholds: { ...thresholdsFor(['auth', 'write']), ...endpointMetrics(ENDPOINTS.auth) },
  summaryTrendStats: SUMMARY_TREND_STATS,
};

export function run() {
  // Xoay vòng qua 200 tài khoản seed.
  const n = 1 + (exec.scenario.iterationInTest % 200);
  authFlow(testPhone(n), PASSWORD);
}

export const handleSummary = makeHandleSummary('s1_auth');
