#!/bin/bash
# DB VM 手動セットアップ / リカバリスクリプト
# 通常は db-vms.bicep の cloud-init が自動実行する。
# cloud-init が失敗した場合のみこのスクリプトを手動実行する。
#
# 使い方:
#   sudo bash db-setup-postgres.sh '<DB_ADMIN_PASSWORD>'
#
# DB_ADMIN_PASSWORD は Bicep デプロイ時の dbAdminPassword パラメータと同一の値を渡す。
# 省略した場合は Key Vault の db-admin-password シークレット値、
# それも取得できない場合は 'placeholder' が使用される（要後修正）。

set -e

# パスワード取得（引数 > KV > env ファイル > placeholder の優先順）
if [ -n "$1" ]; then
  DB_USER_PASS="$1"
elif command -v az >/dev/null 2>&1; then
  KV_NAME=$(az keyvault list --resource-group rg-library-vmss-prod --query "[0].name" -o tsv 2>/dev/null || echo "")
  if [ -n "$KV_NAME" ]; then
    DB_USER_PASS=$(az keyvault secret show --vault-name "$KV_NAME" --name db-admin-password --query value -o tsv 2>/dev/null || echo "")
  fi
fi
DB_USER_PASS="${DB_USER_PASS:-$(grep DB_PASSWORD /etc/library-app/env 2>/dev/null | cut -d= -f2 || echo placeholder)}"

# PGDG リポジトリを追加して PostgreSQL 16 をインストール
apt-get update -y
apt-get install -y curl ca-certificates gnupg

# PGDG GPG キー追加
curl -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc | gpg --dearmor -o /etc/apt/keyrings/postgresql.gpg

# PGDG リポジトリ追加
echo "deb [signed-by=/etc/apt/keyrings/postgresql.gpg] https://apt.postgresql.org/pub/repos/apt jammy-pgdg main" \
  > /etc/apt/sources.list.d/pgdg.list

apt-get update -y
apt-get install -y postgresql-16

# PostgreSQL 起動確認
systemctl enable postgresql
systemctl start postgresql
sleep 5
systemctl is-active postgresql

# librarydb と libraryuser を作成
sudo -u postgres psql -c "SELECT 1 FROM pg_database WHERE datname='librarydb'" | grep -q 1 || \
  sudo -u postgres psql -c "CREATE DATABASE librarydb;"

sudo -u postgres psql -c "SELECT 1 FROM pg_roles WHERE rolname='libraryuser'" | grep -q 1 || \
  sudo -u postgres psql -c "CREATE USER libraryuser WITH PASSWORD '$DB_USER_PASS';"

sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE librarydb TO libraryuser;"

# PostgreSQL 15+ では public スキーマの CREATE 権限がデフォルトで剥奪されているため明示的に付与
# ※ これを忘れると Flyway の V001 マイグレーションが "permission denied for schema public" で失敗する
sudo -u postgres psql -d librarydb -c "GRANT ALL ON SCHEMA public TO libraryuser;"
sudo -u postgres psql -d librarydb -c "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO libraryuser;"
sudo -u postgres psql -d librarydb -c "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO libraryuser;"

sudo -u postgres psql -c "\l" | grep librarydb

echo "PostgreSQL setup complete"
