// S2. Gợi ý món ăn — endpoint nặng CPU nhất (LightGBM trong threadpool).
// Profile: smoke | load | stress | soak | breakpoint
// Tham số: -e RATE=<request/giây> cho profile load (mặc định 2).
import { loginAll, logoutAll } from './lib/auth.js';
import { endpointMetrics, pickProfile, SUMMARY_TREND_STATS, thresholdsFor } from './lib/config.js';
import { ENDPOINTS, recommend } from './lib/journeys.js';
import { makeHandleSummary } from './lib/summary.js';

const RATE = parseInt(__ENV.RATE || '2', 10);

const PROFILES = {
  smoke: { executor: 'per-vu-iterations', vus: 1, iterations: 10, maxDuration: '5m' },
  load: {
    executor: 'constant-arrival-rate',
    rate: RATE,
    timeUnit: '1s',
    duration: '10m',
    preAllocatedVUs: 10,
    maxVUs: 100,
  },
  stress: {
    executor: 'ramping-arrival-rate',
    startRate: 2,
    timeUnit: '1s',
    preAllocatedVUs: 20,
    maxVUs: 200,
    stages: [
      { target: 2, duration: '2m' },
      { target: 4, duration: '30s' },
      { target: 4, duration: '2m' },
      { target: 6, duration: '30s' },
      { target: 6, duration: '2m' },
      { target: 8, duration: '30s' },
      { target: 8, duration: '2m' },
      { target: 10, duration: '30s' },
      { target: 10, duration: '2m' },
      { target: 0, duration: '30s' },
    ],
  },
  soak: {
    executor: 'constant-arrival-rate',
    rate: 1,
    timeUnit: '1s',
    duration: __ENV.SOAK_DURATION || '1h',
    preAllocatedVUs: 10,
    maxVUs: 60,
  },
  breakpoint: {
    executor: 'ramping-arrival-rate',
    startRate: 1,
    timeUnit: '1s',
    preAllocatedVUs: 20,
    maxVUs: 300,
    stages: [{ target: 20, duration: '10m' }],
  },
};

export const options = {
  setupTimeout: '10m',
  teardownTimeout: '10m',
  scenarios: { recommendation: { ...pickProfile(PROFILES, 's2_recommendation'), exec: 'run' } },
  thresholds: { ...thresholdsFor(['heavy']), ...endpointMetrics(ENDPOINTS.recommend) },
  summaryTrendStats: SUMMARY_TREND_STATS,
};

export function setup() {
  return loginAll(20);
}

export function run(data) {
  recommend(data);
}

export function teardown(data) {
  logoutAll(data);
}

export const handleSummary = makeHandleSummary('s2_recommendation');
