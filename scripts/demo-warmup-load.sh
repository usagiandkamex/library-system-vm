#!/usr/bin/env bash
# demo-warmup-load.sh — 予測オートスケール学習データ蓄積用ウォームアップ負荷スクリプト
#
# 用途: predictive-autoscale.bicep の学習フェーズ (ForecastOnly) に合わせて
#       平常時のトラフィックパターンを Application Insights / Log Analytics に蓄積する
#
# ⚠ このスクリプトは US4 デモ用であり RPS=10 の低負荷です。
#   US8 デモ（スパイク負荷）には demo-spike-load.sh を使用してください。
#
# 使用例:
#   # 1 回実行（60 分間 RPS=10）
#   export TARGET_URL="https://<AGW-パブリックIP>/api"
#   bash scripts/demo-warmup-load.sh
#
#   # cron で 1 日 4 回（6 時間ごと）実行する場合
#   0 */6 * * * TARGET_URL="https://<AGW-IP>/api" DURATION_MIN=60 bash /path/to/demo-warmup-load.sh >> /var/log/warmup.log 2>&1
#
# 環境変数:
#   TARGET_URL    — バックエンド API の URL（必須）
#   DURATION_MIN  — 負荷継続時間（分）、デフォルト: 60
#   RPS           — 1 秒あたりのリクエスト数、デフォルト: 10

set -euo pipefail

# ────────────────────────────────────────────────────────────────────────────
# パラメーター
# ────────────────────────────────────────────────────────────────────────────
TARGET_URL="${TARGET_URL:-}"
DURATION_MIN="${DURATION_MIN:-60}"
RPS="${RPS:-10}"

if [[ -z "$TARGET_URL" ]]; then
  echo "エラー: TARGET_URL 環境変数を設定してください" >&2
  echo "  例: export TARGET_URL=\"https://<AGW-パブリックIP>/api\"" >&2
  exit 1
fi

DURATION_SEC=$((DURATION_MIN * 60))
ENDPOINTS=(
  "/books"
  "/books?q=java"
  "/books?q=python"
  "/books?q=azure"
  "/books/1"
  "/books/2"
  "/actuator/health"
)

echo "====================================================="
echo "  demo-warmup-load.sh — 学習データ蓄積ウォームアップ"
echo "====================================================="
echo "  TARGET_URL   : $TARGET_URL"
echo "  DURATION_MIN : $DURATION_MIN 分 (${DURATION_SEC} 秒)"
echo "  RPS          : $RPS req/s（平常時トラフィック想定）"
echo "====================================================="
echo "  開始時刻: $(date '+%Y-%m-%d %H:%M:%S')"
echo ""

# ────────────────────────────────────────────────────────────────────────────
# k6 が利用可能な場合は k6 を優先使用
# ────────────────────────────────────────────────────────────────────────────
if command -v k6 &>/dev/null; then
  echo ">>> k6 を使用してウォームアップ負荷を送信します"

  K6_SCRIPT=$(mktemp /tmp/warmup-load-XXXXXX.js)
  trap "rm -f $K6_SCRIPT" EXIT

  ENDPOINTS_JSON=$(printf '"%s",' "${ENDPOINTS[@]}" | sed 's/,$//')

  cat > "$K6_SCRIPT" << EOFK6
import http from 'k6/http';
import { check, sleep } from 'k6';

const TARGET_URL = '${TARGET_URL}';
const ENDPOINTS  = [${ENDPOINTS_JSON}];

export const options = {
  vus: ${RPS},
  duration: '${DURATION_SEC}s',
};

export default function () {
  const path = ENDPOINTS[Math.floor(Math.random() * ENDPOINTS.length)];
  const res = http.get(TARGET_URL + path, {
    headers: { 'Accept': 'application/json' },
    timeout: '10s',
  });
  check(res, {
    'status is 2xx': (r) => r.status >= 200 && r.status < 300,
  });
  // 平常時トラフィックを模倣するため think time を挿入
  sleep(0.5);
}
EOFK6

  k6 run "$K6_SCRIPT"

# ────────────────────────────────────────────────────────────────────────────
# curl ループによる代替実装
# ────────────────────────────────────────────────────────────────────────────
else
  echo ">>> curl ループを使用してウォームアップ負荷を送信します（k6 非検出）"
  echo ""

  START_TIME=$(date +%s)
  END_TIME=$((START_TIME + DURATION_SEC))
  TOTAL_REQS=0
  ENDPOINT_COUNT=${#ENDPOINTS[@]}

  while [[ $(date +%s) -lt $END_TIME ]]; do
    LOOP_START=$(date +%s%N)

    for (( i=0; i<RPS; i++ )); do
      IDX=$(( RANDOM % ENDPOINT_COUNT ))
      URL="${TARGET_URL}${ENDPOINTS[$IDX]}"
      curl -s -o /dev/null \
        --max-time 10 \
        -H "Accept: application/json" \
        "$URL" &
    done
    wait

    TOTAL_REQS=$(( TOTAL_REQS + RPS ))

    LOOP_END=$(date +%s%N)
    ELAPSED_MS=$(( (LOOP_END - LOOP_START) / 1000000 ))
    SLEEP_MS=$(( 1000 - ELAPSED_MS ))
    if [[ $SLEEP_MS -gt 0 ]]; then
      sleep "0.$(printf '%03d' $SLEEP_MS)"
    fi

    ELAPSED_SEC=$(( $(date +%s) - START_TIME ))
    if (( ELAPSED_SEC % 300 == 0 && ELAPSED_SEC > 0 )); then
      echo "  経過: ${ELAPSED_SEC}s / 総リクエスト: ${TOTAL_REQS}"
    fi
  done
fi

# ────────────────────────────────────────────────────────────────────────────
# 完了サマリー
# ────────────────────────────────────────────────────────────────────────────
echo ""
echo "====================================================="
echo "  ウォームアップ完了"
echo "====================================================="
echo "  終了時刻: $(date '+%Y-%m-%d %H:%M:%S')"
echo ""
echo "次のステップ:"
echo "  - predictive-autoscale.bicep の scaleMode=ForecastOnly でデプロイ済みの場合:"
echo "    Azure Portal → vmss-backend-prod → スケーリング → 予測オートスケール"
echo "    で需要予測グラフ（点線）が表示されるようになるまで 7 日以上継続実行してください"
echo ""
echo "cron 設定例（6 時間ごとに 60 分間実行）:"
echo "  0 */6 * * * TARGET_URL=\"${TARGET_URL}\" DURATION_MIN=60 bash $(realpath "$0") >> /var/log/warmup.log 2>&1"
