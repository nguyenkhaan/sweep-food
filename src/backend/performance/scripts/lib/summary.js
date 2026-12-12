// Ghi file kết quả sau mỗi lần chạy (Giai đoạn 2 → dữ liệu cho báo cáo Giai đoạn 3).
//
// Mỗi lần chạy sinh ra:
//   logs/<profile>_test/<thời gian>_<script>_<profile>[_<label>].json  — số liệu đầy đủ
//   stdout                                                — bảng tóm tắt dễ đọc
import { textSummary } from 'https://jslib.k6.io/k6-summary/0.1.0/index.js';
import { BASE_URL, PROFILE } from './config.js';

const STARTED_AT = new Date().toISOString();

function stamp(iso) {
  // 2026-12-12T08:30:00.000Z → 20261212-083000 (UTC)
  return iso.replace(/[-:]/g, '').replace('T', '-').slice(0, 15);
}

function pickValues(metric) {
  if (!metric) return null;
  const v = metric.values;
  const out = {};
  for (const key of Object.keys(v)) out[key] = Math.round(v[key] * 1000) / 1000;
  return out;
}

function thresholdResults(metrics) {
  const results = [];
  for (const [name, metric] of Object.entries(metrics)) {
    if (!metric.thresholds) continue;
    for (const [rule, res] of Object.entries(metric.thresholds)) {
      // Bỏ các threshold "luôn đạt" chỉ dùng để xuất số liệu theo endpoint.
      if (rule === 'max>=0' || rule === 'rate>=0') continue;
      results.push({ metric: name, rule, ok: res.ok });
    }
  }
  return results;
}

function endpointTable(metrics) {
  const rows = {};
  const re = /^http_req_(duration|failed)\{phase:main,name:(.+)\}$/;
  for (const [key, metric] of Object.entries(metrics)) {
    const m = key.match(re);
    if (!m) continue;
    const name = m[2];
    rows[name] = rows[name] || { endpoint: name };
    if (m[1] === 'duration') {
      const v = metric.values;
      Object.assign(rows[name], {
        count: v.count,
        avg_ms: Math.round(v.avg),
        p50_ms: Math.round(v.med),
        p90_ms: Math.round(v['p(90)']),
        p95_ms: Math.round(v['p(95)']),
        p99_ms: Math.round(v['p(99)']),
        max_ms: Math.round(v.max),
      });
    } else {
      rows[name].error_rate = Math.round(metric.values.rate * 10000) / 10000;
    }
  }
  return Object.values(rows)
    .filter((r) => r.count)
    .sort((a, b) => b.count - a.count);
}

function kindTable(metrics) {
  const out = {};
  const re = /^http_req_duration\{phase:main,kind:(\w+)\}$/;
  for (const [key, metric] of Object.entries(metrics)) {
    const m = key.match(re);
    if (m) out[m[1]] = pickValues(metric);
  }
  return out;
}

function flattenChecks(group, out = []) {
  for (const c of group.checks || []) {
    out.push({ check: c.name, passes: c.passes, fails: c.fails });
  }
  for (const g of group.groups || []) flattenChecks(g, out);
  return out;
}

function pad(value, width) {
  const s = String(value);
  return s.length >= width ? s.slice(0, width) : s + ' '.repeat(width - s.length);
}

function renderEndpointTable(rows) {
  if (rows.length === 0) return '';
  const head = `${pad('endpoint', 42)}${pad('count', 8)}${pad('p50', 8)}${pad('p95', 8)}${pad('p99', 8)}${pad('max', 8)}err%`;
  const lines = rows.map(
    (r) =>
      `${pad(r.endpoint, 42)}${pad(r.count, 8)}${pad(r.p50_ms, 8)}${pad(r.p95_ms, 8)}${pad(r.p99_ms, 8)}${pad(r.max_ms, 8)}${((r.error_rate || 0) * 100).toFixed(2)}`,
  );
  return `\n  Theo endpoint (ms):\n  ${head}\n  ${lines.join('\n  ')}\n`;
}

/**
 * Tạo hàm handleSummary cho một script.
 * @param {string} scenario  Mã kịch bản, ví dụ "s7_mixed"
 */
export function makeHandleSummary(scenario) {
  return function handleSummary(data) {
    const finishedAt = new Date().toISOString();
    const label = __ENV.RUN_LABEL ? `_${__ENV.RUN_LABEL.replace(/[^\w.-]/g, '-')}` : '';
    // Mỗi kiểu tải một thư mục: logs/smoke_test/, logs/load_test/, …
    const file = `logs/${PROFILE}_test/${__ENV.RUN_STAMP || stamp(STARTED_AT)}_${scenario}_${PROFILE}${label}.json`;
    const metrics = data.metrics;
    const endpoints = endpointTable(metrics);

    const report = {
      meta: {
        scenario,
        profile: PROFILE,
        label: __ENV.RUN_LABEL || null,
        base_url: BASE_URL,
        users_logged_in: (data.setup_data && data.setup_data.sessions && data.setup_data.sessions.length) || 0,
        git_commit: __ENV.GIT_COMMIT || null,
        started_at: STARTED_AT,
        finished_at: finishedAt,
        test_run_duration_ms: data.state.testRunDurationMs,
        all_thresholds_passed: thresholdResults(metrics).every((t) => t.ok),
        k6_options: {
          scenarios: data.options && data.options.scenarios,
          summaryTrendStats: data.options && data.options.summaryTrendStats,
        },
      },
      overview: {
        http_reqs: pickValues(metrics.http_reqs),
        http_req_duration: pickValues(metrics['http_req_duration{phase:main}']),
        http_req_failed: pickValues(metrics['http_req_failed{phase:main}']),
        http_req_waiting: pickValues(metrics.http_req_waiting),
        http_req_blocked: pickValues(metrics.http_req_blocked),
        http_req_connecting: pickValues(metrics.http_req_connecting),
        iterations: pickValues(metrics.iterations),
        dropped_iterations: pickValues(metrics.dropped_iterations),
        vus_max: pickValues(metrics.vus_max),
        data_received: pickValues(metrics.data_received),
        data_sent: pickValues(metrics.data_sent),
      },
      by_kind: kindTable(metrics),
      by_endpoint: endpoints,
      thresholds: thresholdResults(metrics),
      checks: flattenChecks(data.root_group),
      // Toàn bộ metric gốc của k6 (không có setup_data để tránh lộ token).
      raw_metrics: metrics,
    };

    return {
      stdout:
        textSummary(data, { indent: '  ', enableColors: true }) +
        renderEndpointTable(endpoints) +
        `\n  → Đã ghi kết quả: performance/${file}\n`,
      [file]: JSON.stringify(report, null, 2),
    };
  };
}
