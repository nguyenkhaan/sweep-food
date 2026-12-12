// Lớp bọc quanh k6/http: gắn tag thống nhất, kiểm tra status, parse JSON an toàn.
import http from 'k6/http';
import { check } from 'k6';
import { BASE_URL } from './config.js';

/** UUID v4 cho header Idempotency-Key (không phụ thuộc thư viện ngoài). */
export function uuid() {
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (c) => {
    const r = (Math.random() * 16) | 0;
    return (c === 'x' ? r : (r & 0x3) | 0x8).toString(16);
  });
}

/**
 * Gửi một request và kiểm tra status.
 *
 * @param {string} method  GET | POST | PUT | PATCH | DELETE
 * @param {string} path    Đường dẫn sau BASE_URL, ví dụ "/inventory/batches"
 * @param {object} opts
 * @param {string}   opts.name      Tên endpoint dạng mẫu (gộp các URL có id), ví dụ "GET /inventory/batches/{id}"
 * @param {string}   opts.kind      read | write | heavy | auth | health
 * @param {string}  [opts.token]    Access token
 * @param {object}  [opts.body]     Body JSON
 * @param {object}  [opts.headers]  Header bổ sung
 * @param {boolean} [opts.idempotent] Thêm header Idempotency-Key ngẫu nhiên
 * @param {number[]} [opts.expect]  Danh sách status hợp lệ (mặc định 200)
 * @param {string}  [opts.phase]    main (mặc định) | setup | teardown | token_refresh
 * @returns {{res: object, ok: boolean, json: any}}
 */
export function request(method, path, opts) {
  const headers = { Accept: 'application/json', ...(opts.headers || {}) };
  if (opts.token) headers.Authorization = `Bearer ${opts.token}`;
  if (opts.idempotent) headers['Idempotency-Key'] = uuid();

  let payload = null;
  if (opts.body !== undefined) {
    headers['Content-Type'] = 'application/json';
    payload = JSON.stringify(opts.body);
  }

  const expect = opts.expect || [200];
  const res = http.request(method, `${BASE_URL}${path}`, payload, {
    headers,
    tags: { name: opts.name, kind: opts.kind, phase: opts.phase || 'main' },
    responseCallback: http.expectedStatuses(...expect),
    timeout: opts.timeout || '60s',
  });

  const ok = check(
    res,
    { [`${opts.name} → ${expect.join('/')}`]: (r) => expect.includes(r.status) },
    { kind: opts.kind, phase: opts.phase || 'main' },
  );

  let json = null;
  if (ok && res.body && res.status !== 204) {
    try {
      json = res.json();
    } catch (_) {
      json = null;
    }
  }
  if (!ok && __ENV.DEBUG) {
    console.warn(`[${opts.name}] status=${res.status} body=${String(res.body).slice(0, 300)}`);
  }
  return { res, ok, json };
}

/** Lấy ngẫu nhiên một phần tử của mảng (undefined nếu rỗng). */
export function pick(items) {
  if (!items || items.length === 0) return undefined;
  return items[Math.floor(Math.random() * items.length)];
}

/** Số thực ngẫu nhiên trong [min, max). */
export function between(min, max) {
  return min + Math.random() * (max - min);
}

/** Ngày hôm nay dạng YYYY-MM-DD (giờ Việt Nam, UTC+7). */
export function todayVN() {
  const now = new Date(Date.now() + 7 * 3600 * 1000);
  return now.toISOString().slice(0, 10);
}

/** Thời điểm sau `days` ngày, ISO 8601 có timezone (backend bắt buộc có timezone). */
export function isoInDays(days) {
  return new Date(Date.now() + days * 86400 * 1000).toISOString();
}
