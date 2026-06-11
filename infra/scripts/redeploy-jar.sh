#!/bin/bash
# 最新 JAR をダウンロードしてサービス再起動
set -e
az login --identity --only-show-errors
az storage blob download \
  --auth-mode login \
  --account-name stlibraryxxxxxxxxxxxxxx \
  --container-name backend-artifacts \
  --name library.jar \
  --file /opt/library-app/library.jar \
  --overwrite
chown azureuser:azureuser /opt/library-app/library.jar
echo "Downloaded: $(ls -lh /opt/library-app/library.jar)"
systemctl restart library-app
sleep 12
systemctl is-active library-app
curl -s -o /dev/null -w '%{http_code}' http://localhost:8080/actuator/health
echo
echo DONE
