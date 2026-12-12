// S0. Health baseline — đo giới hạn thuần của uvicorn + mạng + proxy Render (không có DB).
// Profile: smoke | stress | breakpoint
import { endpointMetrics, pickProfile, SUMMARY_TREND_STATS, thresholdsFor } from './lib/config.js';
import { ENDPOINTS, health } from './lib/journeys.js';
import { makeHandleSummary } from './lib/summary.js';

const PROFILES = {
  smoke: { executor: 'constant-arrival-rate', rate: 5, timeUnit: '1s', duration: '30s', preAllocatedVUs: 2 },
  stress: {
    executor: 'ramping-arrival-rate',
    startRate: 10,
    timeUnit: '1s',
    preAllocatedVUs: 50,
    maxVUs: 300,
    stages: [
      { target: 200, duration: '5m' },
      { target: 0, duration: '30s' },
    ],
  },
  breakpoint: {
    executor: 'ramping-arrival-rate',
    startRate: 10,
    timeUnit: '1s',
    preAllocatedVUs: 50,
    maxVUs: 500,
    stages: [{ target: 500, duration: '10m' }],
  },
};

export const options = {
  scenarios: { health: { ...pickProfile(PROFILES, 's0_health'), exec: 'run' } },
  thresholds: { ...thresholdsFor(['health']), ...endpointMetrics(ENDPOINTS.health) },
  summaryTrendStats: SUMMARY_TREND_STATS,
};

export function run() {
  health();
}

export const handleSummary = makeHandleSummary('s0_health');
