#!/bin/bash
# VMSS インスタンス内で実行: IMDS トークンで blob から JAR をダウンロードして再起動
set -e

STORAGE_ACCOUNT="stlibraryxxxxxxxxxxxxxx"
CONTAINER="backend-artifacts"
BLOB_NAME="library.jar"
DEST="/opt/library-app/library.jar"

echo "[1/4] IMDS トークン取得..."
TOKEN=$(curl -sf \
  -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://storage.azure.com/" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['access_token'])")

echo "[2/4] JAR ダウンロード..."
mkdir -p /opt/library-app
curl -sf \
  -H "Authorization: Bearer ${TOKEN}" \
  -H "x-ms-version: 2020-04-08" \
  "https://${STORAGE_ACCOUNT}.blob.core.windows.net/${CONTAINER}/${BLOB_NAME}" \
  -o "${DEST}"

echo "[3/4] 権限設定 & サービス再起動..."
chown azureuser:azureuser "${DEST}"
echo "Downloaded: $(ls -lh ${DEST})"
systemctl restart library-app

echo "[4/4] ヘルスチェック..."
sleep 20
systemctl is-active library-app
curl -sf http://localhost:8080/actuator/health || echo "WARN: health check failed"
echo "DONE"
