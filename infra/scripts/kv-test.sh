#!/bin/bash
TOKEN=$(curl -sf \
  -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https%3A%2F%2Fvault.azure.net" \
  | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('access_token',''))")
echo "TOKEN_LEN=${#TOKEN}"
if [ -z "$TOKEN" ]; then
  echo "ERROR: Could not get KV token from IMDS"
  exit 1
fi

RESULT=$(curl -sf -w "\nHTTP_STATUS:%{http_code}" \
  -H "Authorization: Bearer $TOKEN" \
  "https://kv-prod-yyyyyyyy.vault.azure.net/secrets/db-admin-password?api-version=7.4" 2>&1)
echo "DB_PASS_RESULT: $RESULT"

RESULT2=$(curl -sf -w "\nHTTP_STATUS:%{http_code}" \
  -H "Authorization: Bearer $TOKEN" \
  "https://kv-prod-yyyyyyyy.vault.azure.net/secrets/jwt-signing-key?api-version=7.4" 2>&1)
echo "JWT_KEY_RESULT: $RESULT2"
