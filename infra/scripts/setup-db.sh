#!/bin/bash
# PostgreSQL セットアップスクリプト
set -e

# SQL ファイルを作成
cat > /tmp/setup_db.sql << 'SQLEOF'
CREATE USER libraryuser WITH PASSWORD '<REDACTED_DB_PASSWORD>';
CREATE DATABASE librarydb OWNER libraryuser ENCODING 'UTF8' LC_COLLATE 'C.UTF-8' LC_CTYPE 'C.UTF-8' TEMPLATE template0;
GRANT ALL PRIVILEGES ON DATABASE librarydb TO libraryuser;
SQLEOF

# 実行
sudo -u postgres psql -f /tmp/setup_db.sql

# librarydb に接続して libraryuser のスキーマ権限を付与
sudo -u postgres psql -d librarydb -c "GRANT ALL ON SCHEMA public TO libraryuser;"

# 確認
sudo -u postgres psql -c "\l" | grep -E "(librarydb|Name)"
sudo -u postgres psql -c "\du" | grep -E "(libraryuser|Role)"
echo "DB SETUP DONE"
