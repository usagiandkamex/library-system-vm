#!/bin/bash
set -e

echo "[setup] Installing prerequisites..."
apt-get install -y curl ca-certificates lsb-release

echo "[setup] Adding PostgreSQL PGDG repository..."
install -d /usr/share/postgresql-common/pgdg
curl -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc --fail https://www.postgresql.org/media/keys/ACCC4CF8.asc
sh -c "echo \"deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt $(lsb_release -cs)-pgdg main\" > /etc/apt/sources.list.d/pgdg.list"

apt-get update
echo "[setup] Installing PostgreSQL 16..."
apt-get install -y postgresql-16

systemctl enable postgresql@16-main
systemctl start postgresql@16-main

echo "[setup] Waiting for PostgreSQL..."
for i in $(seq 1 12); do
  if sudo -u postgres psql -c "SELECT 1" >/dev/null 2>&1; then
    echo "[setup] PostgreSQL ready"
    break
  fi
  echo "[setup] attempt $i..."
  sleep 5
done

echo "[setup] Configuring postgresql.conf for remote connections..."
PG_CONF="/etc/postgresql/16/main/postgresql.conf"
PG_HBA="/etc/postgresql/16/main/pg_hba.conf"
sed -i "s/#listen_addresses = 'localhost'/listen_addresses = '*'/" $PG_CONF

echo "# Allow backend subnet" >> $PG_HBA
echo "host    all             all             10.1.1.0/24             md5" >> $PG_HBA

systemctl restart postgresql@16-main
sleep 3

echo "[setup] Creating database and user..."
DB_PASS="DB_USER_PASSWORD_PLACEHOLDER"
sudo -u postgres psql -c "SELECT 1 FROM pg_database WHERE datname='librarydb'" | grep -q 1 || sudo -u postgres psql -c "CREATE DATABASE librarydb;"
sudo -u postgres psql -c "SELECT 1 FROM pg_roles WHERE rolname='libraryuser'" | grep -q 1 || sudo -u postgres psql -c "CREATE USER libraryuser WITH PASSWORD '$DB_PASS';"
sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE librarydb TO libraryuser;"
sudo -u postgres psql -d librarydb -c "GRANT ALL ON SCHEMA public TO libraryuser;"
sudo -u postgres psql -d librarydb -c "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO libraryuser;"
sudo -u postgres psql -d librarydb -c "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO libraryuser;"
echo "[setup] DB primary setup complete"

# 確認
sudo -u postgres psql -c "\l" | grep librarydb
sudo -u postgres psql -c "\du" | grep libraryuser
