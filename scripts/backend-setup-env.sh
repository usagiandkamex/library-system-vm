#!/bin/bash
set -e

KV_NAME="kv-prod-yyyyyyyy"
DB_IP="10.1.2.5"

# KV 用 IMDS トークン取得
KV_TOKEN=$(curl -sf \
  -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https%3A%2F%2Fvault.azure.net" \
  | python3 -c "import sys,json; print(json.load(sys.stdin).get('access_token',''))")

if [ -z "$KV_TOKEN" ]; then
  echo "ERROR: Failed to get KV token from IMDS"
  exit 1
fi
echo "KV token length: ${#KV_TOKEN}"

# DB パスワード取得
DB_PASSWORD=$(curl -sf \
  -H "Authorization: Bearer $KV_TOKEN" \
  "https://${KV_NAME}.vault.azure.net/secrets/db-admin-password?api-version=7.4" \
  | python3 -c "import sys,json; print(json.load(sys.stdin).get('value',''))")

if [ -z "$DB_PASSWORD" ]; then
  echo "ERROR: Failed to get db-admin-password from KV"
  exit 1
fi
echo "DB password retrieved"

# JWT 署名鍵取得
JWT_KEY=$(curl -sf \
  -H "Authorization: Bearer $KV_TOKEN" \
  "https://${KV_NAME}.vault.azure.net/secrets/jwt-signing-key?api-version=7.4" \
  | python3 -c "import sys,json; print(json.load(sys.stdin).get('value',''))")

if [ -z "$JWT_KEY" ]; then
  echo "ERROR: Failed to get jwt-signing-key from KV"
  exit 1
fi
echo "JWT key retrieved"

# env ファイル書き込み
mkdir -p /etc/library-app
cat > /etc/library-app/env << ENVEOF
DB_URL=jdbc:postgresql://${DB_IP}:5432/librarydb
DB_USERNAME=libraryuser
DB_PASSWORD=${DB_PASSWORD}
JWT_SIGNING_KEY=${JWT_KEY}
AZURE_KEYVAULT_ENDPOINT=https://${KV_NAME}.vault.azure.net/
SERVER_PORT=8080
ENVEOF

chmod 600 /etc/library-app/env
echo "env file written"
cat /etc/library-app/env | grep -v PASSWORD | grep -v JWT

systemctl restart library-app
sleep 10
systemctl is-active library-app
journalctl -u library-app -n 20 --no-pager
