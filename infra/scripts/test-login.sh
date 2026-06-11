#!/bin/bash
cat > /tmp/login.json << 'EOF'
{"username":"user01","password":"Password@123"}
EOF
echo "=== Login test ==="
curl -s -X POST http://localhost:8080/api/auth/login \
  -H 'Content-Type: application/json' \
  -d @/tmp/login.json
echo
echo "=== Wrong password test ==="
cat > /tmp/login_bad.json << 'EOF'
{"username":"user01","password":"wrongpass"}
EOF
curl -s -X POST http://localhost:8080/api/auth/login \
  -H 'Content-Type: application/json' \
  -d @/tmp/login_bad.json
echo
echo "=== LB login test ==="
curl -s -X POST http://10.1.1.4:8080/api/auth/login \
  -H 'Content-Type: application/json' \
  -d @/tmp/login.json
echo
echo DONE
