#!/bin/bash
# バックエンド VMSS: env ファイル設定 + JAR ダウンロード + サービス起動
set -e

# Java パスを確認し、service ファイルを修正
JAVA_PATH=$(which java)
echo "Java path: $JAVA_PATH"

# /usr/lib/jvm/msopenjdk-21/bin/java が存在しない場合はシンボリックリンクを作成
mkdir -p /usr/lib/jvm/msopenjdk-21/bin
if [ ! -f /usr/lib/jvm/msopenjdk-21/bin/java ]; then
  ln -sf "$JAVA_PATH" /usr/lib/jvm/msopenjdk-21/bin/java
  echo "Created symlink: /usr/lib/jvm/msopenjdk-21/bin/java -> $JAVA_PATH"
fi

# env ファイルを設定
cat > /etc/library-app/env << 'ENVEOF'
DB_URL=jdbc:postgresql://10.1.2.5:5432/librarydb
DB_USERNAME=libraryuser
DB_PASSWORD=<REDACTED_DB_PASSWORD>
JWT_SIGNING_KEY=<REDACTED_JWT_KEY>
AZURE_KEYVAULT_ENDPOINT=https://kv-prod-xxxxxxxx.vault.azure.net/
SERVER_PORT=8080
ENVEOF
chmod 600 /etc/library-app/env
echo "env file configured"
cat /etc/library-app/env | grep -v PASSWORD | grep -v JWT

# az CLI がインストールされているか確認
if ! command -v az &> /dev/null; then
  echo "Installing Azure CLI..."
  curl -sL https://aka.ms/InstallAzureCLIDeb | bash
fi

# Managed Identity で JAR をダウンロード
echo "Downloading JAR with managed identity..."
az login --identity --only-show-errors
az storage blob download \
  --auth-mode login \
  --account-name stlibraryxxxxxxxxxxxxxx \
  --container-name backend-artifacts \
  --name library.jar \
  --file /opt/library-app/library.jar \
  --overwrite
echo "JAR downloaded: $(ls -lh /opt/library-app/library.jar)"

# 所有者を azureuser に変更
chown azureuser:azureuser /opt/library-app/library.jar
chown azureuser:azureuser /etc/library-app/env

# サービス再起動
systemctl daemon-reload
systemctl restart library-app
sleep 5
systemctl is-active library-app
echo "SETUP COMPLETE"
