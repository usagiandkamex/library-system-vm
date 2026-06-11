#!/bin/bash
set -e

# libraryuser パスワード設定
sudo -u postgres psql -c "ALTER USER libraryuser WITH PASSWORD '<REDACTED_DB_PASSWORD>';"
echo "Password set"

# リモート接続許可（バックエンドサブネット 10.1.0.0/16 から）
grep -q "host librarydb libraryuser" /etc/postgresql/16/main/pg_hba.conf || \
  echo "host librarydb libraryuser 10.1.0.0/16 scram-sha-256" >> /etc/postgresql/16/main/pg_hba.conf

# listen_addresses を * に設定
grep -q "^listen_addresses" /etc/postgresql/16/main/postgresql.conf || \
  sed -i "s/#listen_addresses = 'localhost'/listen_addresses = '*'/" /etc/postgresql/16/main/postgresql.conf

systemctl restart postgresql
sleep 3
systemctl is-active postgresql
ss -tlnp | grep 5432
echo "DB setup complete"
