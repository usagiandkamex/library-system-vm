#!/usr/bin/env bash
# demo-spike-load.sh — US8 横断 E2E デモ専用スパイク負荷スクリプト
#
# 用途: デモ当日に BackendVMSS に高負荷を注入してアラートを発報させる
# ⚠ 学習データ蓄積には demo-warmup-load.sh を使用すること（RPS=10）
#
# 使用例:
#   export TARGET_URL="https://<AGW-パブリックIP>/api"
#   export DURATION_MIN=15
#   export RPS=200
#   bash scripts/demo-spike-load.sh
#
# 環境変数:
#   TARGET_URL    — バックエンド API の URL（必須）
#   DURATION_MIN  — 負荷継続時間（分）、デフォルト: 15
#   RPS           — 1 秒あたりのリクエスト数、デフォルト: 200

set -euo pipefail

# ────────────────────────────────────────────────────────────────────────────
# パラメーター
# ────────────────────────────────────────────────────────────────────────────
TARGET_URL="${TARGET_URL:-}"
DURATION_MIN="${DURATION_MIN:-15}"
RPS="${RPS:-200}"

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
  "/books/1"
  "/books/2"
  "/actuator/health"
)

echo "====================================================="
echo "  demo-spike-load.sh — US8 スパイク負荷注入"
echo "====================================================="
echo "  TARGET_URL   : $TARGET_URL"
echo "  DURATION_MIN : $DURATION_MIN 分 (${DURATION_SEC} 秒)"
echo "  RPS          : $RPS req/s"
echo "====================================================="
echo "  開始時刻: $(date '+%Y-%m-%d %H:%M:%S')"
echo ""
echo "⚠ このスクリプトは US8 デモ専用です。学習データ蓄積には"
echo "  demo-warmup-load.sh を使用してください。"
echo ""

# ────────────────────────────────────────────────────────────────────────────
# k6 が利用可能な場合は k6 を優先使用（より高精度な負荷制御）
# ────────────────────────────────────────────────────────────────────────────
if command -v k6 &>/dev/null; then
  echo ">>> k6 を使用して負荷を注入します"

  K6_SCRIPT=$(mktemp /tmp/spike-load-XXXXXX.js)
  trap "rm -f $K6_SCRIPT" EXIT

  # エンドポイント一覧を JSON 配列として埋め込む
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
}
EOFK6

  k6 run "$K6_SCRIPT"

# ────────────────────────────────────────────────────────────────────────────
# curl ループによる代替実装（k6 が利用できない環境向け）
# ────────────────────────────────────────────────────────────────────────────
else
  echo ">>> curl ループを使用して負荷を注入します（k6 非検出）"
  echo "    ※ 正確な RPS 制御が必要な場合は k6 をインストールしてください"
  echo ""

  START_TIME=$(date +%s)
  END_TIME=$((START_TIME + DURATION_SEC))
  TOTAL_REQS=0
  ERROR_REQS=0
  ENDPOINT_COUNT=${#ENDPOINTS[@]}

  # RPS に応じた並列度（curl の同時実行プロセス数の近似）
  PARALLEL=$(( RPS > 50 ? 50 : RPS ))

  while [[ $(date +%s) -lt $END_TIME ]]; do
    LOOP_START=$(date +%s%N)

    # 1 秒分のリクエストを並列で送出
    for (( i=0; i<PARALLEL; i++ )); do
      IDX=$(( RANDOM % ENDPOINT_COUNT ))
      URL="${TARGET_URL}${ENDPOINTS[$IDX]}"
      {
        HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" \
          --max-time 10 \
          -H "Accept: application/json" \
          "$URL" 2>/dev/null || echo "000")
        if [[ "$HTTP_CODE" -lt 200 || "$HTTP_CODE" -ge 300 ]]; then
          echo "ERROR:$HTTP_CODE:$URL"
        fi
      } &
    done
    wait

    TOTAL_REQS=$(( TOTAL_REQS + PARALLEL ))

    # 1 秒間隔を維持
    LOOP_END=$(date +%s%N)
    ELAPSED_MS=$(( (LOOP_END - LOOP_START) / 1000000 ))
    SLEEP_MS=$(( 1000 - ELAPSED_MS ))
    if [[ $SLEEP_MS -gt 0 ]]; then
      sleep "0.$(printf '%03d' $SLEEP_MS)"
    fi

    ELAPSED_SEC=$(( $(date +%s) - START_TIME ))
    if (( ELAPSED_SEC % 30 == 0 && ELAPSED_SEC > 0 )); then
      echo "  経過: ${ELAPSED_SEC}s / 総リクエスト: ${TOTAL_REQS}"
    fi
  done
fi

# ────────────────────────────────────────────────────────────────────────────
# 完了サマリー
# ────────────────────────────────────────────────────────────────────────────
echo ""
echo "====================================================="
echo "  負荷注入完了"
echo "====================================================="
echo "  終了時刻: $(date '+%Y-%m-%d %H:%M:%S')"
echo ""
echo "次の確認ステップ:"
echo "  1. Azure Monitor → アラート で alert-cpu-dynamic-prod が Fired になっていること"
echo "  2. SRE Agent ダッシュボード → Incidents で新規インシデントが起票されていること"
echo "  3. vmss-backend-prod → インスタンス でスケールアウトが発動していること"
echo "  (tests/e2e/us8-closed-loop-test.md のチェックリストに従って確認してください)"
