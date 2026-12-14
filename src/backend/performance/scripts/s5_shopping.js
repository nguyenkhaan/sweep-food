// S5. Đi chợ — nhiều thao tác ghi nhỏ, liên tiếp trên shopping list.
// Profile: smoke | load | spike
import { loginAll, logoutAll } from './lib/auth.js';
import { endpointMetrics, pickProfile, SUMMARY_TREND_STATS, thresholdsFor } from './lib/config.js';
import { ENDPOINTS, goShopping } from './lib/journeys.js';
import { makeHandleSummary } from './lib/summary.js';

const PROFILES = {
  smoke: { executor: 'constant-vus', vus: 1, duration: '1m' },
  load: {
    executor: 'ramping-vus',
    startVUs: 0,
    stages: [
      { target: 30, duration: '2m' },
      { target: 30, duration: '10m' },
      { target: 0, duration: '1m' },
    ],
  },
  spike: {
    executor: 'ramping-vus',
    startVUs: 5,
    stages: [
      { target: 5, duration: '1m' }, // nền
      { target: 80, duration: '10s' }, // giờ đi chợ cuối tuần
      { target: 80, duration: '1m' },
      { target: 5, duration: '10s' },
      { target: 5, duration: '2m' }, // quan sát hồi phục
    ],
  },
};

export const options = {
  setupTimeout: '10m',
  teardownTimeout: '10m',
  scenarios: { shopping: { ...pickProfile(PROFILES, 's5_shopping'), exec: 'run' } },
  thresholds: { ...thresholdsFor(['read', 'write']), ...endpointMetrics(ENDPOINTS.shopping) },
  summaryTrendStats: SUMMARY_TREND_STATS,
};

export function setup() {
  return loginAll(100);
}

export function run(data) {
  goShopping(data);
}

export function teardown(data) {
  logoutAll(data);
}

export const handleSummary = makeHandleSummary('s5_shopping');
