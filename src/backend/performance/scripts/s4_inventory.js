// S4. Quản lý tủ bếp — journey đọc + ghi có transaction và ledger.
// Profile: smoke | load | stress
import { loginAll, logoutAll } from './lib/auth.js';
import { endpointMetrics, pickProfile, SUMMARY_TREND_STATS, thresholdsFor } from './lib/config.js';
import { ENDPOINTS, manageInventory } from './lib/journeys.js';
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
  stress: {
    executor: 'ramping-vus',
    startVUs: 0,
    stages: [
      { target: 30, duration: '1m' },
      { target: 30, duration: '3m' },
      { target: 60, duration: '1m' },
      { target: 60, duration: '3m' },
      { target: 100, duration: '1m' },
      { target: 100, duration: '3m' },
      { target: 0, duration: '1m' },
    ],
  },
};

export const options = {
  setupTimeout: '10m',
  teardownTimeout: '10m',
  scenarios: { inventory: { ...pickProfile(PROFILES, 's4_inventory'), exec: 'run' } },
  thresholds: { ...thresholdsFor(['read', 'write']), ...endpointMetrics(ENDPOINTS.inventory) },
  summaryTrendStats: SUMMARY_TREND_STATS,
};

export function setup() {
  return loginAll(100);
}

export function run(data) {
  manageInventory(data);
}

export function teardown(data) {
  logoutAll(data);
}

export const handleSummary = makeHandleSummary('s4_inventory');
