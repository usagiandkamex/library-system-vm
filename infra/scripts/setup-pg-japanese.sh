#!/bin/bash
# PostgreSQL に japanese テキスト検索設定を追加
# pgroonga がない場合は simple で代替（日本語の形態素解析なし）
set -e

# pgroonga のインストールを試みる（日本語全文検索拡張）
echo "Installing pgroonga..."
curl -sL "https://packages.groonga.org/ubuntu/groonga-apt-source-latest-jammy.deb" -o /tmp/groonga.deb
dpkg -i /tmp/groonga.deb || true
apt-get update -y 2>&1 | tail -3
DEBIAN_FRONTEND=noninteractive apt-get install -y postgresql-16-pgdg-pgroonga 2>&1 | tail -5 || {
  echo "pgroonga install failed, using simple config as fallback"
  # pgroonga なしの場合は japanese を simple で定義
  sudo -u postgres psql -c "CREATE TEXT SEARCH CONFIGURATION japanese (COPY = simple);" 2>&1 || true
  sudo -u postgres psql -c "\dF japanese" 2>&1
  echo "FALLBACK DONE"
  exit 0
}

# pgroonga を有効化
sudo -u postgres psql -c "CREATE EXTENSION IF NOT EXISTS pgroonga;" 2>&1
echo "pgroonga installed"

# japanese テキスト検索設定を作成（pgroonga ベース）
sudo -u postgres psql -c "CREATE TEXT SEARCH CONFIGURATION japanese (COPY = simple);" 2>&1 || true
sudo -u postgres psql -d librarydb -c "CREATE TEXT SEARCH CONFIGURATION japanese (COPY = simple);" 2>&1 || true
sudo -u postgres psql -d librarydb -c "\dF japanese" 2>&1
echo "SETUP DONE"
