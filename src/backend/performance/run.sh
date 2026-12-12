#!/usr/bin/env bash
# Chạy một kịch bản K6 và lưu kết quả vào performance/logs/<profile>_test/.
#
# Cách dùng:
#   BASE_URL=https://<staging>.onrender.com/api ./run.sh <kịch bản> <profile> [tham số k6 thêm]
#
# Ví dụ:
#   BASE_URL=https://x.onrender.com/api ./run.sh s0_health smoke
#   BASE_URL=https://x.onrender.com/api ./run.sh s7_mixed load -e NORMAL_RATE=3
#   BASE_URL=https://x.onrender.com/api RUN_LABEL=after-pool20 ./run.sh s7_mixed breakpoint
#
# Biến môi trường hỗ trợ: BASE_URL (bắt buộc), RUN_LABEL, USERS, PASSWORD, NORMAL_RATE,
# RATE, SPIKE_VUS, SOAK_DURATION, THINK, DEBUG, RAW (=1 để ghi thêm số liệu theo thời gian).
# Nếu máy chưa cài k6, script tự dùng Docker image grafana/k6.
set -euo pipefail

cd "$(dirname "$0")"

if [[ $# -lt 2 ]]; then
  echo "Cách dùng: BASE_URL=... $0 <kịch bản> <profile> [tham số k6 thêm]"
  echo "Kịch bản: $(ls scripts/*.js | xargs -n1 basename | sed 's/\.js$//' | tr '\n' ' ')"
  exit 1
fi

SCRIPT="$1"
PROFILE="$2"
shift 2

if [[ ! -f "scripts/${SCRIPT}.js" ]]; then
  echo "Không tìm thấy scripts/${SCRIPT}.js"
  exit 1
fi
if [[ -z "${BASE_URL:-}" ]]; then
  echo "Thiếu BASE_URL, ví dụ: BASE_URL=https://<staging>.onrender.com/api"
  exit 1
fi

LOG_DIR="logs/${PROFILE}_test"
mkdir -p "${LOG_DIR}"
GIT_COMMIT="$(git rev-parse --short HEAD 2>/dev/null || echo unknown)"
STAMP="$(date -u +%Y%m%d-%H%M%S)"
LABEL_SUFFIX="${RUN_LABEL:+_${RUN_LABEL}}"
NOTES="${LOG_DIR}/${STAMP}_${SCRIPT}_${PROFILE}${LABEL_SUFFIX}.notes.md"

ENV_ARGS=(-e "BASE_URL=${BASE_URL}" -e "PROFILE=${PROFILE}" -e "GIT_COMMIT=${GIT_COMMIT}" -e "RUN_STAMP=${STAMP}")
for var in RUN_LABEL USERS PASSWORD NORMAL_RATE RATE SPIKE_VUS SOAK_DURATION THINK DEBUG; do
  if [[ -n "${!var:-}" ]]; then
    ENV_ARGS+=(-e "${var}=${!var}")
  fi
done

OUT_ARGS=()
if [[ "${RAW:-0}" == "1" ]]; then
  OUT_ARGS+=(--out "csv=${LOG_DIR}/${STAMP}_${SCRIPT}_${PROFILE}${LABEL_SUFFIX}.csv.gz")
fi

# Ghi chú thủ công cho số liệu phía server (k6 không đo được) — dùng cho báo cáo Giai đoạn 3.
cat > "${NOTES}" <<EOF
# Ghi chú: ${SCRIPT} / ${PROFILE}${LABEL_SUFFIX}

- Thời gian bắt đầu (UTC): ${STAMP}
- Commit backend: ${GIT_COMMIT}
- BASE_URL: ${BASE_URL}
- Tham số thêm: ${*:-(không)}

## Số liệu phía server (điền sau khi chạy)

| Chỉ số | Giá trị |
|---|---|
| Render CPU cao nhất (%) | |
| Render RAM cao nhất (MB / 512) | |
| Service có restart không? | |
| Neon: số connection cao nhất | |
| Neon: CPU / query time bất thường | |
| Redis: bất thường | |
| CPU máy chạy k6 cao nhất (%) | |

## Quan sát

- Log lỗi trên Render (ví dụ QueuePool timeout, 5xx, OOM):
- Ghi chú khác:
EOF

echo "▶ ${SCRIPT} / ${PROFILE}  →  ${BASE_URL}"
echo "  Ghi chú server: performance/${NOTES}"

set +e
if command -v k6 >/dev/null 2>&1; then
  k6 run "${ENV_ARGS[@]}" "${OUT_ARGS[@]}" "$@" "scripts/${SCRIPT}.js"
  CODE=$?
else
  echo "  (k6 chưa được cài, dùng Docker image grafana/k6)"
  docker run --rm -i --network host --user "$(id -u):$(id -g)" \
    -v "$PWD:/perf" -w /perf grafana/k6:latest \
    run "${ENV_ARGS[@]}" "${OUT_ARGS[@]}" "$@" "scripts/${SCRIPT}.js"
  CODE=$?
fi
set -e

case $CODE in
  0) echo "✔ Hoàn tất — tất cả threshold đạt." ;;
  99) echo "✘ Hoàn tất — có threshold KHÔNG đạt (xem bảng phía trên và file JSON)." ;;
  *) echo "✘ k6 kết thúc với mã ${CODE}." ;;
esac
echo "  Nhớ điền số liệu Render/Neon vào performance/${NOTES}"
exit $CODE
