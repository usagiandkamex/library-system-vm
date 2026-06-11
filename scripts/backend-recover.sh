#!/bin/bash
set -e
mkdir -p /opt/library-app

TOKEN=$(curl -sf \
  -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https%3A%2F%2Fstorage.azure.com%2F" \
  | python3 -c "import sys,json; print(json.load(sys.stdin).get('access_token',''))")

echo "Token length: ${#TOKEN}"

if [ -z "$TOKEN" ]; then
  echo "ERROR: Failed to get token from IMDS"
  exit 1
fi

curl -sf \
  -H "Authorization: Bearer $TOKEN" \
  -H "x-ms-version: 2020-04-08" \
  "https://stlibraryxxxxxxxxxxxxxx.blob.core.windows.net/backend-artifacts/library.jar" \
  -o /opt/library-app/library.jar

ls -lh /opt/library-app/library.jar
chown azureuser:azureuser /opt/library-app/library.jar

systemctl restart library-app
sleep 8
systemctl is-active library-app
