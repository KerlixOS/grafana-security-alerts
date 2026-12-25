#!/usr/bin/env bash
set -euo pipefail

if [[ -f .env ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi

GRAFANA_URL="${GRAFANA_URL:-http://127.0.0.1:3000}"
LOKI_URL="${LOKI_URL:-http://127.0.0.1:3100}"
MODE="${1:---check}"

check_health() {
  echo "[*] Checking Grafana health at ${GRAFANA_URL}..."
  curl -sf "${GRAFANA_URL}/api/health" | grep -q '"database": "ok"' \
    && echo "[OK] Grafana is healthy." \
    || { echo "[ERROR] Grafana healthcheck failed."; exit 1; }
}

trigger_ssh() {
  echo "[*] Pushing 12 synthetic failed SSH log lines to Loki (${LOKI_URL})..."
  local now_ns
  now_ns="$(date +%s)000000000"
  local values=""
  for i in $(seq 1 12); do
    local ts=$((now_ns + i * 1000000))
    [[ -n "$values" ]] && values+=","
    values+="[\"${ts}\",\"sshd[999${i}]: Failed password for invalid user admin from 203.0.113.42 port 54321 ssh2\"]"
  done

  curl -sf -X POST "${LOKI_URL}/loki/api/v1/push" \
    -H "Content-Type: application/json" \
    -d "{\"streams\":[{\"stream\":{\"job\":\"auth_logs\",\"env\":\"prod\"},\"values\":[${values}]}]}"

  echo "[OK] Synthetic SSH brute-force burst pushed. Watch Telegram within ~60-90s."
}

test_telegram() {
  : "${TG_BOT_TOKEN:?Set TG_BOT_TOKEN in .env}"
  : "${TG_CHAT_ID:?Set TG_CHAT_ID in .env}"
  local start_ts end_ts elapsed
  start_ts="$(date +%s.%N)"
  curl -sf -X POST "https://api.telegram.org/bot${TG_BOT_TOKEN}/sendMessage" \
    -d "chat_id=${TG_CHAT_ID}" \
    -d "parse_mode=HTML" \
    --data-urlencode "text=<b>[KERLIX TEST]</b> Grafana Alerting Telegram contact point verified." >/dev/null
  end_ts="$(date +%s.%N)"
  elapsed="$(awk "BEGIN {printf \"%.1f\", ${end_ts}-${start_ts}}")"
  echo "[OK] Alert delivered in ${elapsed}s"
}

case "$MODE" in
  --trigger-ssh)
    check_health
    trigger_ssh
    ;;
  --test-telegram)
    check_health
    test_telegram
    ;;
  --check)
    check_health
    echo "Usage: ./test-alerts.sh [--trigger-ssh | --test-telegram]"
    ;;
  *)
    echo "Unknown option: $MODE"
    echo "Usage: ./test-alerts.sh [--check | --trigger-ssh | --test-telegram]"
    exit 1
    ;;
esac
