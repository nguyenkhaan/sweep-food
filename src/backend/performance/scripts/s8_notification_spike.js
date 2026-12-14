// S8. Mở app hàng loạt sau push notification (~8h sáng, sau expiration_scan_job).
// Profile: smoke | spike
// Tham số: -e SPIKE_VUS=<số người mở app cùng lúc> (mặc định 100, cần USERS >= SPIKE_VUS
//          để mỗi VU là một người dùng khác nhau).
// Lưu ý: chạy lại seed_loadtest.sql trước mỗi lần chạy để thông báo trở về UNREAD.
import { loginAll, logoutAll } from './lib/auth.js';
import { endpointMetrics, pickProfile, SUMMARY_TREND_STATS, thresholdsFor } from './lib/config.js';
import { ENDPOINTS, openFromNotification } from './lib/journeys.js';
import { makeHandleSummary } from './lib/summary.js';

const SPIKE_VUS = parseInt(__ENV.SPIKE_VUS || '100', 10);

const PROFILES = {
  smoke: { executor: 'per-vu-iterations', vus: 1, iterations: 1, maxDuration: '1m' },
  // Tất cả VU bắt đầu cùng lúc, mỗi VU mở app đúng 1 lần.
  spike: { executor: 'per-vu-iterations', vus: SPIKE_VUS, iterations: 1, maxDuration: '5m' },
};

export const options = {
  setupTimeout: '15m',
  teardownTimeout: '15m',
  scenarios: { notification: { ...pickProfile(PROFILES, 's8_notification_spike'), exec: 'run' } },
  thresholds: { ...thresholdsFor(['read', 'write']), ...endpointMetrics(ENDPOINTS.notification) },
  summaryTrendStats: SUMMARY_TREND_STATS,
};

export function setup() {
  return loginAll(SPIKE_VUS);
}

export function run(data) {
  openFromNotification(data);
}

export function teardown(data) {
  logoutAll(data);
}

export const handleSummary = makeHandleSummary('s8_notification_spike');
