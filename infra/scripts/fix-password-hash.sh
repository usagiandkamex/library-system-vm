#!/bin/bash
# users テーブルのパスワードハッシュを正しいものに更新
# $2b$12$sdhbU1Ka5ux99/33PWpBluga.ESPcybDudqWFz35Q7L5b3wn6M8.K = bcrypt(Password@123, cost=12)
export PGPASSWORD='<REDACTED_DB_PASSWORD>'

HASH='$2b$12$sdhbU1Ka5ux99/33PWpBluga.ESPcybDudqWFz35Q7L5b3wn6M8.K'

echo "=== Updating password hashes ==="
psql -h 10.1.2.5 -U libraryuser -d librarydb -c "UPDATE users SET password_hash = '${HASH}';"

echo "=== Verify user count ==="
psql -h 10.1.2.5 -U libraryuser -d librarydb -c "SELECT COUNT(*) FROM users;"

echo DONE
