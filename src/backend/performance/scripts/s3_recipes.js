// S3. Khám phá công thức — journey chủ yếu đọc (recipes, ingredients, favorites).
// Profile: smoke | load | stress
import { loginAll, logoutAll } from './lib/auth.js';
import { endpointMetrics, pickProfile, SUMMARY_TREND_STATS, thresholdsFor } from './lib/config.js';
import { ENDPOINTS, browseRecipes } from './lib/journeys.js';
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
  scenarios: { browse: { ...pickProfile(PROFILES, 's3_recipes'), exec: 'run' } },
  thresholds: { ...thresholdsFor(['read', 'write']), ...endpointMetrics(ENDPOINTS.browse) },
  summaryTrendStats: SUMMARY_TREND_STATS,
};

export function setup() {
  return loginAll(100);
}

export function run(data) {
  browseRecipes(data);
}

export function teardown(data) {
  logoutAll(data);
}

export const handleSummary = makeHandleSummary('s3_recipes');
