#!/bin/bash
set -e

KV_TOKEN=$(curl -sf \
  -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https%3A%2F%2Fvault.azure.net" \
  | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('access_token',''))")

if [ -z "$KV_TOKEN" ]; then
  echo "ERROR: Could not get KV token"
  exit 1
fi
echo "KV token obtained"

KV_BASE="https://kv-prod-xxxxxxxx.vault.azure.net"

DB_PASS=$(curl -sf \
  -H "Authorization: Bearer $KV_TOKEN" \
  "${KV_BASE}/secrets/db-admin-password?api-version=7.4" \
  | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('value',''))")

JWT_KEY=$(curl -sf \
  -H "Authorization: Bearer $KV_TOKEN" \
  "${KV_BASE}/secrets/jwt-signing-key?api-version=7.4" \
  | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('value',''))")

if [ -z "$DB_PASS" ] || [ -z "$JWT_KEY" ]; then
  echo "ERROR: Failed to get secrets (DB_PASS=${#DB_PASS} JWT_KEY=${#JWT_KEY})"
  exit 1
fi
echo "Secrets obtained"

DB_PRIMARY_IP=$(cloud-init query userdata 2>/dev/null | grep -oP '(?<=jdbc:postgresql://)[0-9.]+' | head -1)
if [ -z "$DB_PRIMARY_IP" ]; then
  DB_PRIMARY_IP="10.1.2.5"
fi
echo "DB_PRIMARY_IP=$DB_PRIMARY_IP"

printf '%s\n' \
  "DB_URL=jdbc:postgresql://${DB_PRIMARY_IP}:5432/librarydb" \
  "DB_USERNAME=libraryuser" \
  "DB_PASSWORD=${DB_PASS}" \
  "JWT_SIGNING_KEY=${JWT_KEY}" \
  "AZURE_KEYVAULT_ENDPOINT=${KV_BASE}/" \
  "SERVER_PORT=8080" \
  > /etc/library-app/env

chmod 600 /etc/library-app/env
echo "env file written ($(wc -l < /etc/library-app/env) lines)"

systemctl restart library-app
sleep 5
systemctl is-active library-app
echo "--- journal tail ---"
journalctl -u library-app -n 20 --no-pager
