// S6. Lên thực đơn → đi chợ → nấu ăn — journey dài, có recommendation và meal-plan proposal.
// Profile: smoke | load | stress
import { loginAll, logoutAll } from './lib/auth.js';
import { endpointMetrics, pickProfile, SUMMARY_TREND_STATS, thresholdsFor } from './lib/config.js';
import { ENDPOINTS, planAndCook } from './lib/journeys.js';
import { makeHandleSummary } from './lib/summary.js';

const PROFILES = {
  smoke: { executor: 'per-vu-iterations', vus: 1, iterations: 3, maxDuration: '5m' },
  load: {
    executor: 'ramping-vus',
    startVUs: 0,
    stages: [
      { target: 10, duration: '2m' },
      { target: 10, duration: '10m' },
      { target: 0, duration: '1m' },
    ],
  },
  stress: {
    executor: 'ramping-vus',
    startVUs: 0,
    stages: [
      { target: 10, duration: '1m' },
      { target: 10, duration: '3m' },
      { target: 20, duration: '1m' },
      { target: 20, duration: '3m' },
      { target: 40, duration: '1m' },
      { target: 40, duration: '3m' },
      { target: 0, duration: '1m' },
    ],
  },
};

export const options = {
  setupTimeout: '10m',
  teardownTimeout: '10m',
  scenarios: { mealplan: { ...pickProfile(PROFILES, 's6_meal_plan_cooking'), exec: 'run' } },
  thresholds: { ...thresholdsFor(['read', 'write', 'heavy']), ...endpointMetrics(ENDPOINTS.mealplan) },
  summaryTrendStats: SUMMARY_TREND_STATS,
};

export function setup() {
  return loginAll(40);
}

export function run(data) {
  planAndCook(data);
}

export function teardown(data) {
  logoutAll(data);
}

export const handleSummary = makeHandleSummary('s6_meal_plan_cooking');
