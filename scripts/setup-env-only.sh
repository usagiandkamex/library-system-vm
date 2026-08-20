#!/bin/bash
# 新規 VMSS インスタンスの env 設定（スケールアウト復旧用）。
# シークレットは VMSS の Managed Identity で Key Vault から取得する（環境変数で上書き可。要 KV Secrets User ロール）。
RESOURCE_GROUP="${RESOURCE_GROUP:-rg-library-vmss-prod}"
az login --identity --only-show-errors >/dev/null 2>&1 || true

# Key Vault 名・エンドポイントを取得
KV_NAME="$(az keyvault list -g "$RESOURCE_GROUP" --query "[0].name" -o tsv)"
: "${AZURE_KEYVAULT_ENDPOINT:=$(az keyvault list -g "$RESOURCE_GROUP" --query "[0].properties.vaultUri" -o tsv)}"
: "${AZURE_KEYVAULT_ENDPOINT:?Key Vault を取得できません（az login ∕ 権限を確認）}"

# シークレットは Key Vault から取得（環境変数で上書き可）
: "${DB_PASSWORD:=$(az keyvault secret show --vault-name "$KV_NAME" --name db-admin-password --query value -o tsv 2>/dev/null)}"
: "${JWT_SIGNING_KEY:=$(az keyvault secret show --vault-name "$KV_NAME" --name jwt-signing-key --query value -o tsv 2>/dev/null)}"
: "${DB_PASSWORD:?DB_PASSWORD を取得できません（KV Secrets User ロール付与を確認）}"
: "${JWT_SIGNING_KEY:?JWT_SIGNING_KEY を取得できません（KV Secrets User ロール付与を確認）}"
mkdir -p /etc/library-app
cat > /etc/library-app/env << ENVEOF
DB_URL=jdbc:postgresql://10.1.2.5:5432/librarydb
DB_USERNAME=libraryuser
DB_PASSWORD=${DB_PASSWORD}
JWT_SIGNING_KEY=${JWT_SIGNING_KEY}
AZURE_KEYVAULT_ENDPOINT=${AZURE_KEYVAULT_ENDPOINT}
SERVER_PORT=8080
ENVEOF
chmod 600 /etc/library-app/env
echo "ENV_OK"
grep -v PASSWORD /etc/library-app/env | grep -v JWT
systemctl daemon-reload
systemctl restart library-app
echo "RESTART_OK"
