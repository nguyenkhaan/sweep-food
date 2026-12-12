// Cấu hình dùng chung: URL, profile tải, SLO (thresholds).
//
// Biến môi trường (truyền bằng -e KEY=VALUE):
//   BASE_URL      URL gốc của API, có hậu tố /api      (mặc định http://localhost:4000/api)
//   PROFILE       smoke | load | stress | spike | soak | breakpoint
//   USERS         Số tài khoản test đăng nhập trong setup()          (mặc định tùy script, tối đa 200)
//   PASSWORD      Mật khẩu tài khoản test                            (mặc định LoadTest@2026)
//   NORMAL_RATE   Tải "bình thường" của S7, tính bằng journey/giây   (mặc định 2 ≈ 10 RPS)
//   SOAK_DURATION Thời lượng giữ tải của soak                        (mặc định 2h)
//   RUN_LABEL     Nhãn thêm vào tên file kết quả, ví dụ "before-cache"

export const BASE_URL = (__ENV.BASE_URL || 'http://localhost:4000/api').replace(/\/+$/, '');
export const PROFILE = (__ENV.PROFILE || 'smoke').toLowerCase();
/** Số tài khoản sẽ đăng nhập: lấy từ -e USERS, nếu không có thì dùng mặc định của script. */
export function userCount(defaultCount) {
  return Math.min(parseInt(__ENV.USERS || String(defaultCount), 10), 200);
}
export const PASSWORD = __ENV.PASSWORD || 'LoadTest@2026';
export const NORMAL_RATE = parseFloat(__ENV.NORMAL_RATE || '2');
export const SOAK_DURATION = __ENV.SOAK_DURATION || '2h';

// SLO theo LOAD_TEST_PLAN.md mục 2.2. Request được gắn tag `kind`:
//   read | write | heavy | auth | health.
// Chỉ request thuộc phase "main" mới tính vào SLO (không tính login trong setup()).
export const SLO = {
  read: ['p(95)<500', 'p(99)<1000'],
  write: ['p(95)<800', 'p(99)<1500'],
  heavy: ['p(95)<2000', 'p(99)<4000'],
  auth: ['p(95)<1500', 'p(99)<3000'],
  health: ['p(95)<100', 'p(99)<300'],
};

// Cách dừng sớm theo từng profile:
//   stress     : cho phép vượt SLO (mục đích là quan sát), chỉ dừng khi lỗi > 20%
//                để không tiếp tục bắn vào một server đã chết.
//   breakpoint : dừng ngay khi p95 vượt SLO hoặc lỗi > 5% → mức tải lúc dừng
//                chính là năng lực tối đa còn đạt SLO.
//   còn lại    : không dừng sớm, chỉ báo pass/fail ở cuối.
const ABORT_POLICY = {
  stress: { abortOnSlo: false, abortOnErrors: true, maxErrorRate: 0.2 },
  breakpoint: { abortOnSlo: true, abortOnErrors: true, maxErrorRate: 0.05 },
};

/**
 * Tạo thresholds (SLO) cho các nhóm request mà một script sử dụng.
 * @param {string[]} kinds  Các nhóm `kind` cần áp SLO, ví dụ ['read', 'write'].
 */
export function thresholdsFor(kinds) {
  const policy = ABORT_POLICY[PROFILE] || { abortOnSlo: false, abortOnErrors: false, maxErrorRate: 0.01 };
  const abortable = (rule, enabled) =>
    enabled ? { threshold: rule, abortOnFail: true, delayAbortEval: '30s' } : rule;

  const thresholds = {
    'http_req_failed{phase:main}': [abortable(`rate<${policy.maxErrorRate}`, policy.abortOnErrors)],
    'http_req_duration{phase:main}': ['max>=0'],
    'checks{phase:main}': ['rate>0.99'],
  };
  for (const kind of kinds) {
    thresholds[`http_req_duration{phase:main,kind:${kind}}`] = [
      abortable(SLO[kind][0], policy.abortOnSlo), // p95: có thể dừng sớm
      SLO[kind][1], // p99: chỉ để báo cáo
    ];
  }
  return thresholds;
}

/**
 * Threshold "luôn đạt" cho từng endpoint. Không dùng để đánh giá pass/fail mà để
 * k6 xuất số liệu riêng của từng endpoint vào file kết quả (k6 chỉ xuất submetric
 * khi có threshold tham chiếu tới nó).
 */
export function endpointMetrics(names) {
  const thresholds = {};
  for (const name of new Set(names)) {
    thresholds[`http_req_duration{phase:main,name:${name}}`] = ['max>=0'];
    thresholds[`http_req_failed{phase:main,name:${name}}`] = ['rate>=0'];
  }
  return thresholds;
}

// Các metric tóm tắt cần có trong file kết quả.
export const SUMMARY_TREND_STATS = ['avg', 'min', 'med', 'max', 'p(90)', 'p(95)', 'p(99)', 'count'];

/** Chọn cấu hình theo PROFILE; báo lỗi rõ ràng nếu script không hỗ trợ profile đó. */
export function pickProfile(profiles, scriptName) {
  const profile = profiles[PROFILE];
  if (!profile) {
    throw new Error(
      `${scriptName} không hỗ trợ PROFILE=${PROFILE}. Các profile hợp lệ: ${Object.keys(profiles).join(', ')}`,
    );
  }
  return profile;
}
