#!/bin/bash
# バックエンドインスタンスに最新 JAR をダウンロードしてサービス再起動するスクリプト
set -e

echo "[1/4] IMDS からトークン取得..."
TOKEN=$(curl -sf \
  -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https%3A%2F%2Fstorage.azure.com%2F" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['access_token'])")

if [ -z "$TOKEN" ]; then
  echo "ERROR: トークン取得失敗"
  exit 1
fi
echo "[1/4] トークン取得成功"

echo "[2/4] JAR ダウンロード..."
curl -sf \
  -H "Authorization: Bearer $TOKEN" \
  -H "x-ms-version: 2020-04-08" \
  "https://stlibraryxxxxxxxxxxxxxx.blob.core.windows.net/backend-artifacts/library.jar" \
  -o /opt/library-app/library.jar
echo "[2/4] JAR ダウンロード完了: $(du -sh /opt/library-app/library.jar)"

echo "[3/4] パーミッション設定..."
chown azureuser:azureuser /opt/library-app/library.jar
chmod 640 /opt/library-app/library.jar

echo "[4/4] サービス再起動..."
systemctl restart library-app
echo "完了"
