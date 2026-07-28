#!/bin/bash
mkdir -p /etc/library-app
cat > /etc/library-app/env << 'ENVEOF'
DB_URL=jdbc:postgresql://10.1.2.5:5432/librarydb
DB_USERNAME=libraryuser
DB_PASSWORD=<REDACTED_DB_PASSWORD>
JWT_SIGNING_KEY=<REDACTED_JWT_KEY>
AZURE_KEYVAULT_ENDPOINT=https://kv-prod-xxxxxxxx.vault.azure.net/
SERVER_PORT=8080
ENVEOF
chmod 600 /etc/library-app/env
echo "ENV_OK"
grep -v PASSWORD /etc/library-app/env | grep -v JWT
systemctl daemon-reload
systemctl restart library-app
echo "RESTART_OK"
