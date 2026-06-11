#!/bin/bash
# PostgreSQL libraryuser パスワード設定
PASS='<REDACTED_DB_PASSWORD>'
sudo -u postgres psql -c "ALTER ROLE libraryuser WITH ENCRYPTED PASSWORD '$PASS';"
sudo -u postgres psql -c "\du libraryuser"
# pg_hba.conf に md5 認証を追加（バックエンドサブネットからの接続を許可）
echo "host librarydb libraryuser 10.1.1.0/24 md5" >> /etc/postgresql/16/main/pg_hba.conf
echo "host librarydb libraryuser 10.1.2.0/24 md5" >> /etc/postgresql/16/main/pg_hba.conf
# listen_addresses を全インターフェースに設定
sed -i "s/#listen_addresses = 'localhost'/listen_addresses = '*'/" /etc/postgresql/16/main/postgresql.conf
systemctl reload postgresql
echo "POSTGRES CONFIG DONE"
