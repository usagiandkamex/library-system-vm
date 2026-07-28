#!/bin/bash
# env ファイルを設定して library-app を再起動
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
chown root:root /etc/library-app/env
echo "env set: $(grep -v PASSWORD /etc/library-app/env | grep -v JWT)"
# /opt/library-app/library.jar が存在するか確認
ls -lh /opt/library-app/library.jar 2>&1
systemctl daemon-reload
systemctl restart library-app
echo "restarted, waiting 30s..."
sleep 30
systemctl is-active library-app
journalctl -u library-app -n 5 --no-pager
echo "SETUP_DONE"
