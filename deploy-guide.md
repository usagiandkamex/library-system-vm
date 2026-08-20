# 図書館書籍検索システム — Azure VM デプロイ手順書

**バージョン**: 1.10
**対象環境**: Microsoft Azure (Japan East)
**最終更新**: 2026-08-17
**分類**: 公開

---

## 目次

1. [システム概要](#1-システム概要)
2. [前提条件](#2-前提条件)
3. [ビルド手順](#3-ビルド手順)
4. [Azure インフラのデプロイ（Phase 1: HTTP）](#4-azure-インフラのデプロイphase-1-http)
5. [TLS 証明書の準備（ローカル作業）](#5-tls-証明書の準備ローカル作業)
6. [TLS 証明書の Key Vault インポート](#6-tls-証明書の-key-vault-インポート)
7. [Azure インフラの再デプロイ（Phase 2: HTTPS）](#7-azure-インフラの再デプロイphase-2-https)
8. [アーティファクトのアップロード](#8-アーティファクトのアップロード)
9. [VMSS 起動確認](#9-vmss-起動確認)
10. [動作確認](#10-動作確認)
11. [アプリケーション更新デプロイ](#11-アプリケーション更新デプロイ)
12. [ロールバック手順](#12-ロールバック手順)
13. [環境の削除](#13-環境の削除)
14. [トラブルシューティング](#14-トラブルシューティング)
15. [付録](#15-付録)

---

## 1. システム概要

本書は、図書館書籍検索システムを Microsoft Azure 上の仮想マシン環境へデプロイするための手順書です。

### 1.1 システム構成

| レイヤー | 技術 | Azure リソース | 備考 |
|---|---|---|---|
| フロントエンド | React 18 + TypeScript | VMSS (Standard_D2s_v3 × 2以上) | nginx でホスティング |
| バックエンド | Spring Boot 3.x / Java 21 | VMSS (Standard_D2s_v3 × 2以上) | Internal Load Balancer 経由 |
| データベース | PostgreSQL 16 | VM × 2 (Standard_D2s_v3) | pg_auto_failover (Primary/Replica) |
| 公開エンドポイント | TLS 終端・HTTP→HTTPS リダイレクト | Application Gateway Standard_v2 | Key Vault 証明書参照 |
| ネットワーク | Hub-Spoke VNet | Azure Firewall / NSG / VNet Peering | Japan East リージョン |
| 監視 | Azure Monitor | Log Analytics / Application Insights | Azure Monitor Agent |
| シークレット管理 | Azure Key Vault | Key Vault (RBAC) | Managed Identity でアクセス |

### 1.2 ネットワーク構成

```
Internet
  ↓ HTTPS (443) / HTTP (80→443 リダイレクト)
Application Gateway (Public IP: pip-agw-prod)
  ↓ HTTP (80)
Frontend VMSS (snet-frontend: 10.1.0.0/24)
  ↓ HTTP (8080)
Internal Load Balancer (10.1.1.4)
  ↓ HTTP (8080)
Backend VMSS (snet-backend: 10.1.1.0/24)
  ↓ PostgreSQL (5432)
DB Primary VM / Replica VM (snet-db: 10.1.2.0/24)

Hub VNet (10.0.0.0/22): Azure Firewall (UDR でアウトバウンド制御)
Spoke VNet (10.1.0.0/20): アプリ全レイヤー
```

### 1.3 デプロイフロー概要

このシステムは **2 フェーズのデプロイ**を採用しています。AGW が TLS 証明書を参照するには先に証明書を Key Vault に登録する必要があるため、以下の順序で進めます。

```
[Phase 1] 証明書なしで全インフラを構築（AGW は HTTP のみで起動）
    ↓
[証明書インポート] ローカルで作成した PFX を Key Vault に登録
    ↓
[Phase 2] AGW に TLS 証明書を適用して再デプロイ（HTTPS 有効化）
```

---

## 2. 前提条件

### 2.1 必要なツール

| ツール | バージョン | 用途 |
|---|---|---|
| Azure CLI | 2.60.0 以上 | インフラデプロイ |
| Bicep CLI | 最新版 | `az bicep install` で自動インストール |
| Java JDK | 21 LTS (Eclipse Adoptium) | バックエンドビルド |
| Apache Maven | 3.9.x | バックエンドビルド |
| Node.js | 20 LTS 以上 | フロントエンドビルド |
| PowerShell | 7.x 以上 | 証明書生成（`New-SelfSignedCertificate`） |
| Git | 最新版 | ソース取得 |

### 2.2 Azure 権限

| ロール | スコープ | 用途 |
|---|---|---|
| Contributor | サブスクリプション | リソース作成・変更 |
| User Access Administrator | サブスクリプション | Managed Identity へのロール割り当て |
| Key Vault Certificates Officer | Key Vault | 証明書インポート |

### 2.3 Azure 環境情報の確認

```powershell
# サインイン確認
az account show --query '{name:name, subscriptionId:id, tenantId:tenantId}' -o table
```

---

## 3. ビルド手順

### 3.1 リポジトリの取得

```powershell
git clone https://github.com/<org>/library-system-vm.git
cd library-system-vm
```

### 3.2 バックエンド（Spring Boot）のビルド

```powershell
# リポジトリルートに移動してからビルド
cd (git rev-parse --show-toplevel)
cd backend
mvn package -DskipTests
# 成果物確認: target/library-*.jar
```

### 3.3 フロントエンド（React）のビルド

```powershell
# リポジトリルートに移動してからビルド
cd (git rev-parse --show-toplevel)
cd frontend
npm ci
npm run build
# 成果物確認: dist/ に index.html と assets/ が生成されること
```

---

## 4. Azure インフラのデプロイ（Phase 1: HTTP）

### 4.1 Azure サインインとリソースプロバイダー登録

```powershell
# サインイン
az login --tenant <YOUR_TENANT_ID>
az account set --subscription <YOUR_SUBSCRIPTION_ID>

# リソースプロバイダー登録（初回のみ）
$providers = @(
    'Microsoft.AlertsManagement',
    'Microsoft.Insights',
    'Microsoft.OperationalInsights',
    'Microsoft.KeyVault',
    'Microsoft.Compute',
    'Microsoft.Network',
    'Microsoft.Storage',
    'Microsoft.ManagedIdentity'
)
foreach ($p in $providers) {
    $state = az provider show --namespace $p --query "registrationState" -o tsv 2>$null
    if ($state -ne 'Registered') {
        Write-Host "登録中: $p ..."
        az provider register --namespace $p --wait
    } else {
        Write-Host "登録済み: $p"
    }
}
```

### 4.2 シークレットを環境変数に設定

```powershell
# JWT_SIGNING_KEY: 暗号論的乱数で 512 bit（64 バイト）の Base64 文字列を生成（推奨）
$env:JWT_SIGNING_KEY     = [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(64))
$env:DB_ADMIN_PASSWORD   = '<DB 管理者パスワード>'
$env:VMSS_ADMIN_PASSWORD = '<VMSS インスタンスの管理者パスワード>'
# ALERT_EMAIL: アラート通知先メールアドレス（任意。未設定時は main.bicepparam の既定値 alerts@example.com が使われます）
$env:ALERT_EMAIL         = '<アラート通知先メールアドレス>'
```

> **注意**: 環境変数はシェルセッション内でのみ有効です。セッションを閉じると消えます。
>
> **JWT_SIGNING_KEY について**: JJWT（Spring Security JWT ライブラリ）は最低 256 bit（32 バイト）の鍵を要求します。人手で考えた文字列はエントロピーが低く実質的な強度が不足するため、上記のように `RandomNumberGenerator` を使った暗号論的乱数で生成してください。生成される文字列は Base64 エンコードで 88 文字（512 bit 相当）です。

### 4.3 ストレージの事前作成（初回のみ）

VMSS 起動時に Blob Storage からアーティファクトを取得するため、
先にストレージを作成してアーティファクトをアップロードします。

```powershell
# リポジトリルートに戻ってから infra へ移動（どのサブディレクトリからでも動作）
cd (git rev-parse --show-toplevel)
cd infra

# ストレージアカウントのみ作成
az deployment sub create `
  --location japaneast `
  --template-file storage-bootstrap.bicep `
  --parameters env=prod `
  --name "storage-bootstrap-$(Get-Date -Format 'yyyyMMdd-HHmmss')"

# ストレージアカウント名を取得
$StorageAccountName = az storage account list `
  --resource-group rg-library-vmss-prod `
  --query "[0].name" -o tsv

# 現在のユーザーに Storage Blob Data Contributor を付与
$StorageId = az storage account show `
  --name $StorageAccountName --resource-group rg-library-vmss-prod `
  --query "id" -o tsv
$UserId = az ad signed-in-user show --query "id" -o tsv
az role assignment create `
  --assignee $UserId `
  --role "Storage Blob Data Contributor" `
  --scope $StorageId

Write-Host "RBAC 伝播待ち（90 秒）..."
Start-Sleep -Seconds 90
```

### 4.4 アーティファクトのアップロード

> **注意**: `applicationinsights-agent.jar` はバックエンド起動に **必須** です。欠落すると Java VM が起動直後にクラッシュします（`scripts/deploy-artifacts.ps1` がまとめて処理します）。

```powershell
cd ..  # リポジトリルートへ戻る

# 3 点すべてをアップロード（library.jar / applicationinsights-agent.jar / frontend.tar.gz）
.\scripts\deploy-artifacts.ps1 -Env prod -UploadOnly
```

### 4.5 Phase 1 デプロイ実行（TLS なし・HTTP のみ）

```powershell
# リポジトリルートに戻ってから infra へ移動
cd (git rev-parse --show-toplevel)
cd infra
# deployDcr=false: LAW テーブルが未初期化のため DCR・アラートルールをスキップ（Phase 2 で作成）
az deployment sub create `
  --location japaneast `
  --template-file main.bicep `
  --parameters main.bicepparam `
  --parameters deployDcr=false `
  --name "deploy-phase1-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
```

`tlsCertSecretId` を渡さないため、AGW は HTTP（port 80）のみで起動します。

### 4.6 AGW パブリック IP の確認

```powershell
$AgwIp = az network public-ip show `
  --resource-group rg-library-vmss-prod `
  --name pip-agw-prod `
  --query "ipAddress" -o tsv
Write-Host "AGW Public IP: $AgwIp"
```

> この IP アドレスを次の手順（5. TLS 証明書の準備）で使用します。

### 4.7 DB VM のデータベース初期セットアップ確認

DB プライマリ VM の cloud-init がデプロイ時に `librarydb` データベースと `libraryuser` ユーザーを自動作成します。
通常は手動操作不要ですが、完了確認または cloud-init 失敗時の対処として以下を実行してください。

**cloud-init 完了確認:**

```powershell
# DB プライマリ VM の cloud-init ステータス確認
az vm run-command invoke `
  --resource-group rg-library-vmss-prod `
  --name vm-db-primary-prod `
  --command-id RunShellScript `
  --scripts "cloud-init status --wait && sudo -u postgres psql -c '\\l' | grep librarydb" `
  --query "value[0].message" -o tsv
```

**cloud-init 失敗時の手動リカバリ:**

cloud-init が失敗した場合は以下を実行してください。`$env:DB_ADMIN_PASSWORD` には手順 4.2 で設定した値を使用します。

> **注意**: PowerShell で `az vm run-command invoke --scripts "..."` を使う場合、`\"` を含むスクリプトは文字列が途中で切れます。
> ヒアストリング `@'...'@` で変数に格納し `@filepath` 経由で渡す（以下の方法）か、Base64 エンコードして渡してください。

```powershell
# DB VM で直接 DB セットアップを実行（一時ファイル経由で引用符破損を回避）
# ※ Azure VM 起動直後の unattended-upgrades による dpkg ロック競合も考慮した完全版
$dbScript = @'
#!/bin/bash
# dpkg ロック解放待ち（unattended-upgrades との競合回避）
while fuser /var/lib/dpkg/lock-frontend >/dev/null 2>&1; do echo "Waiting for dpkg lock..."; sleep 10; done
# PostgreSQL 16 インストール（未インストールの場合）
if ! command -v psql >/dev/null 2>&1; then
  DEBIAN_FRONTEND=noninteractive apt-get install -o DPkg::Lock::Timeout=300 -y curl ca-certificates lsb-release
  install -d /usr/share/postgresql-common/pgdg
  curl -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc --fail https://www.postgresql.org/media/keys/ACCC4CF8.asc
  sh -c 'echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt $(lsb_release -cs)-pgdg main" > /etc/apt/sources.list.d/pgdg.list'
  DEBIAN_FRONTEND=noninteractive apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -o DPkg::Lock::Timeout=300 -y postgresql-16
  systemctl enable postgresql@16-main
  systemctl start postgresql@16-main
  sleep 15
fi
# DB・ユーザー作成
sudo -u postgres psql -c "SELECT 1 FROM pg_database WHERE datname='librarydb'" | grep -q 1 || sudo -u postgres psql -c "CREATE DATABASE librarydb;"
sudo -u postgres psql -c "SELECT 1 FROM pg_roles WHERE rolname='libraryuser'" | grep -q 1 || sudo -u postgres psql -c "CREATE USER libraryuser WITH PASSWORD 'DB_PLACEHOLDER';"
sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE librarydb TO libraryuser;"
sudo -u postgres psql -d librarydb -c "GRANT ALL ON SCHEMA public TO libraryuser;"
sudo -u postgres psql -d librarydb -c "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO libraryuser;"
sudo -u postgres psql -d librarydb -c "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO libraryuser;"
# リモート接続許可
sed -i "s/^#*listen_addresses.*/listen_addresses = '*'/" /etc/postgresql/16/main/postgresql.conf
grep -q 10.1.1.0/24 /etc/postgresql/16/main/pg_hba.conf || echo "host all all 10.1.1.0/24 scram-sha-256" >> /etc/postgresql/16/main/pg_hba.conf
systemctl restart postgresql@16-main
echo "DB primary setup complete"
'@

# DB_PLACEHOLDER を実際のパスワードに置換して一時ファイルに保存
($dbScript -replace 'DB_PLACEHOLDER', $env:DB_ADMIN_PASSWORD) | Set-Content "$env:TEMP\db-setup.sh" -Encoding UTF8

az vm run-command invoke `
  --resource-group rg-library-vmss-prod `
  --name vm-db-primary-prod `
  --command-id RunShellScript `
  --scripts "@$env:TEMP\db-setup.sh" `
  --query "value[0].message" -o tsv

Remove-Item "$env:TEMP\db-setup.sh" -Force
```

> **重要**: `libraryuser` のパスワードは Bicep デプロイ時の `dbAdminPassword` パラメータ（= `$env:DB_ADMIN_PASSWORD`）と必ず一致させてください。
> パスワードが一致しない場合、バックエンドの DB 接続が失敗します。

---

## 5. TLS 証明書の準備（ローカル作業）

AGW で HTTPS を有効化するために TLS 証明書を準備します。
本番環境では CA 署名証明書（Let's Encrypt 等）を使用してください。
開発・検証環境では以下の自己署名証明書で代替できます。

> **前提**: PowerShell 7.x 以上（Windows の場合）

```powershell
# ① 証明書を生成（有効期限 2 年）
# DnsName の第一引数を実際のドメインまたは IP に変更してください
# $AgwIp は手順 4.6 で確認した値を使用

$cert = New-SelfSignedCertificate `
  -Subject "CN=library.example.jp" `
  -DnsName "library.example.jp", $AgwIp `
  -KeyAlgorithm RSA `
  -KeyLength 2048 `
  -CertStoreLocation "Cert:\CurrentUser\My" `
  -NotAfter (Get-Date).AddYears(2)

Write-Host "Thumbprint: $($cert.Thumbprint)"

# ② PFX ファイルとしてエクスポート（パスワードを設定）
$pfxPassword = ConvertTo-SecureString -String "<PFX パスワード>" -Force -AsPlainText
Export-PfxCertificate `
  -Cert "Cert:\CurrentUser\My\$($cert.Thumbprint)" `
  -FilePath "$HOME\library-agw.pfx" `
  -Password $pfxPassword

Write-Host "PFX exported: $HOME\library-agw.pfx"
```

> **メモ**: PFX ファイルのパスとパスワードを控えておいてください（手順 6 で使用）。

---

## 6. TLS 証明書の Key Vault インポート

Phase 1 デプロイで Key Vault が作成されました。証明書をインポートします。

> **再デプロイ時の注意**: Phase 1 を再実行した場合、前回インポートした `agw-tls-cert` が Key Vault に残っている可能性があります。手順 6.1 で KV 名を取得後、以下のコマンドで証明書の存在を確認してください。証明書が有効期限内であれば手順 5（証明書生成・エクスポート）はスキップして手順 6.2 から進めます。
> ```powershell
> az keyvault certificate show --vault-name $KvName --name agw-tls-cert `
>   --query "{name:name, expires:attributes.expires, enabled:attributes.enabled}" -o json 2>&1
> ```

### 6.1 Key Vault 名の確認

```powershell
$KvName = az keyvault list `
  --resource-group rg-library-vmss-prod `
  --query "[0].name" -o tsv
Write-Host "Key Vault: $KvName"
```

### 6.2 自分のアカウントに証明書インポート権限を付与

> **重要**: `Key Vault Certificates Officer` ロールは Bicep で管理されていません。Phase 1 を再実行するたびにこの手順を実行してください（既存ロール割り当てがある場合は `RoleAssignmentExists` と表示されますが無視して構いません）。

```powershell
$UserId = az ad signed-in-user show --query "id" -o tsv
$KvId   = az keyvault show --name $KvName --resource-group rg-library-vmss-prod `
  --query "id" -o tsv

az role assignment create `
  --assignee $UserId `
  --role "Key Vault Certificates Officer" `
  --scope $KvId

Write-Host "RBAC 伝播待ち（60 秒）..."
Start-Sleep -Seconds 60
```

### 6.3 証明書のインポート

> **必須手順**: Bicep では Key Vault の `publicNetworkAccess` を `Disabled` に設定しているため、**どのクライアント PC からでも**ローカルから直接インポートすることはできません。以下の手順①③で一時的にアクセスを開放・復元しながらインポートしてください。

> **⚠️ 必ず①②③を順番に実行してください。** ① を実行してから 60 秒待機しないと、② が `ForbiddenByConnection` エラーで失敗します。

```powershell
# ① 一時的にパブリックアクセスを有効化（デフォルトアクションを Allow に変更）
#    ※ この手順を省略すると ② が ForbiddenByConnection で失敗します
az keyvault update `
  --name $KvName `
  --resource-group rg-library-vmss-prod `
  --public-network-access Enabled `
  --default-action Allow

Write-Host "伝播待ち（60秒）..."
Start-Sleep -Seconds 60

# ② 証明書インポート（① の完了後に実行すること）
az keyvault certificate import `
  --vault-name $KvName `
  --name agw-tls-cert `
  --file "$HOME\library-agw.pfx" `
  --password "<PFX パスワード>" `
  --query "{name:name, sid:sid}" -o json

# ③ インポート完了後に Disabled に戻す
az keyvault update `
  --name $KvName `
  --resource-group rg-library-vmss-prod `
  --public-network-access Disabled `
  --default-action Deny `
  --query "{publicAccess:properties.publicNetworkAccess, defaultAction:properties.networkAcls.defaultAction}" -o json
```

インポート成功時（手順②）の出力例：

```json
{
  "name": "agw-tls-cert",
  "sid": "https://<kv-name>.vault.azure.net/secrets/agw-tls-cert/<バージョン>"
}
```

> **補足**: Phase 2 デプロイ実行時に Bicep が KV の `publicNetworkAccess=Disabled` を再適用するため、手順③を実施しなくてもデプロイ後に自動的に元に戻ります。ただし手順③はセキュリティのベストプラクティスとして実施してください。
> **補足**: 送信元 IP が固定の場合は `--default-action Allow` の代わりに `az keyvault network-rule add --ip-address <IP>/32` で特定 IP のみ許可することも可能ですが、社内プロキシや VPN 環境では送信元 IP が変わる場合があるため `Allow` を推奨します。

### 6.4 証明書シークレット URI の取得

```powershell
# バージョンなし URI（推奨: 証明書更新時も再デプロイ不要）
$KvUri = az keyvault show --name $KvName `
  --resource-group rg-library-vmss-prod `
  --query "properties.vaultUri" -o tsv
$TlsCertSecretId = "${KvUri}secrets/agw-tls-cert"
Write-Host "TLS Cert Secret ID: $TlsCertSecretId"
```

---

## 7. Azure インフラの再デプロイ（Phase 2: HTTPS）

TLS 証明書を AGW に適用して HTTPS を有効化します。

> **重要**: Phase 2 は Phase 1 で DB VM が作成済みの状態で実行します。Azure は既存 VM の `osProfile.customData` 変更を禁止しているため、`deployDbVms=false` を必ず指定してください。

```powershell
# DB プライマリ VM の現在の IP を取得（Dynamic 割り当てのため毎回確認）
$DbPrimaryIp = az network nic show `
  --resource-group rg-library-vmss-prod `
  --name nic-db-primary-prod `
  --query "ipConfigurations[0].privateIPAddress" -o tsv
Write-Host "DB Primary IP: $DbPrimaryIp"

# リポジトリルートに戻ってから infra へ移動
cd (git rev-parse --show-toplevel)
cd infra
# deployDbVms=false: Phase 1 で作成済みの DB VM を変更しない（customData 変更不可のため必須）
az deployment sub create `
  --location japaneast `
  --template-file main.bicep `
  --parameters main.bicepparam `
  --parameters tlsCertSecretId=$TlsCertSecretId `
  --parameters deployDbVms=false `
  --parameters existingDbPrimaryIp=$DbPrimaryIp `
  --name "deploy-phase2-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
```

デプロイ完了後、AGW に以下が追加されます：
- HTTPS リスナー（port 443）＋ Key Vault 証明書
- HTTP（port 80）→ HTTPS（port 443）永久リダイレクト
- AGW UserAssigned Managed Identity（`id-agw-prod`）
- Key Vault Secrets User ロール割り当て（AGW MI + バックエンド VMSS）

---

## 8. アーティファクトのアップロード

手順 5.4 で実施済みの場合はスキップできます。
コードを更新してデプロイし直す場合は以下を実行します。

> **注意**: 以下のスクリプトは `library.jar`・`applicationinsights-agent.jar`・`frontend.tar.gz` の 3 点をアップロードします。  
> `applicationinsights-agent.jar` はバックエンド起動に **必須** です（欠落すると Java VM が起動直後にクラッシュします）。

```powershell
# リポジトリルートに移動してからスクリプトを実行
cd (git rev-parse --show-toplevel)
# deploy-artifacts.ps1 がすべてのアーティファクトをまとめて処理する
# （library.jar / applicationinsights-agent.jar / frontend.tar.gz）
.\scripts\deploy-artifacts.ps1 -Env prod -UploadOnly
```

---

## 9. VMSS 起動確認

VMSS インスタンスは起動時に cloud-init がストレージからアーティファクトを自動取得します。
RBAC 伝播（最大 15 分）のため、完了まで待機が必要な場合があります。

### 9.1 インスタンスの状態確認

> **注意**: VMSS のインスタンス ID はリイメージや再デプロイのたびに増加します（0, 1 から始まるとは限りません）。以下のコマンドで実際の ID を確認してから後続の手順に使用してください。

```powershell
# フロントエンド VMSS（インスタンス ID を確認）
az vmss list-instances `
  --resource-group rg-library-vmss-prod --name vmss-frontend-prod `
  --query "[].{id:instanceId, latest:latestModelApplied, state:provisioningState}" -o table

# バックエンド VMSS（インスタンス ID を確認）
az vmss list-instances `
  --resource-group rg-library-vmss-prod --name vmss-backend-prod `
  --query "[].{id:instanceId, latest:latestModelApplied, state:provisioningState}" -o table

# 変数に格納（後続手順で使用）
$FrontendIds = az vmss list-instances `
  --resource-group rg-library-vmss-prod --name vmss-frontend-prod `
  --query "[].instanceId" -o tsv
$BackendIds = az vmss list-instances `
  --resource-group rg-library-vmss-prod --name vmss-backend-prod `
  --query "[].instanceId" -o tsv
Write-Host "Frontend IDs: $FrontendIds"
Write-Host "Backend IDs:  $BackendIds"
```

> **AIOps / Chaos Studio 利用者へ**: バックエンド VMSS インスタンス ID が変わった場合、`chaos-studio.bicep` の `backendVmssInstanceIds` パラメータも更新が必要です。  
> `az vmss list-instances` で取得した ID を `backendVmssInstanceIds=[X,Y]` として `chaos-studio.bicep` を再デプロイしてください。  
> 古い ID のままでは Chaos Studio 実験実行時に `Unable to find healthy agents` エラーになります。  
> 詳細は [aiops-deploy-guide.md](aiops-deploy-guide.md) §3.5.1 を参照してください。

### 9.2 cloud-init 完了確認

> **注意**: `--instance-id` には手順 9.1 で確認した実際の ID を使用してください。再デプロイ後はインスタンス ID が増加するため `0` が存在しない場合があります。

```powershell
# フロントエンド（9.1 で確認した最初のインスタンス ID を使用）
$FrontendId0 = ($FrontendIds -split "`n")[0].Trim()
az vmss run-command invoke `
  --resource-group rg-library-vmss-prod --name vmss-frontend-prod --instance-id $FrontendId0 `
  --command-id RunShellScript `
  --scripts "cloud-init status; systemctl is-active nginx" `
  --query "value[0].message" -o tsv

# バックエンド（9.1 で確認した最初のインスタンス ID を使用）
$BackendId0 = ($BackendIds -split "`n")[0].Trim()
az vmss run-command invoke `
  --resource-group rg-library-vmss-prod --name vmss-backend-prod --instance-id $BackendId0 `
  --command-id RunShellScript `
  --scripts "cloud-init status; systemctl is-active library-app" `
  --query "value[0].message" -o tsv
```

期待する出力：
```
status: done
active
```

### 9.3 cloud-init 失敗時の手動リカバリ

`status: error` の場合はログを確認します：

```powershell
# フロントエンドのログ確認
az vmss run-command invoke `
  --resource-group rg-library-vmss-prod --name vmss-frontend-prod --instance-id 0 `
  --command-id RunShellScript `
  --scripts "tail -50 /var/log/cloud-init-output.log" `
  --query "value[0].message" -o tsv
```

**バックエンドの手動セットアップ**（cloud-init が失敗した場合）:

```powershell
# ストレージアカウント名・DB IP・KV 名を変数に設定してから実行
$StorageAccountName = az storage account list `
  --resource-group rg-library-vmss-prod --query "[0].name" -o tsv
$DbPrimaryIp = az vm show `
  --resource-group rg-library-vmss-prod --name vm-db-primary-prod `
  --query "privateIps" -d -o tsv
$KvUri = az keyvault show `
  --resource-group rg-library-vmss-prod `
  --query "[0].properties.vaultUri" -o tsv 2>$null
if (-not $KvUri) {
  $KvName = az keyvault list --resource-group rg-library-vmss-prod --query "[0].name" -o tsv
  $KvUri  = az keyvault show --name $KvName --resource-group rg-library-vmss-prod `
    --query "properties.vaultUri" -o tsv
}

# バックエンドインスタンスにリカバリスクリプトを送信
foreach ($id in @(0, 1)) {
  az vmss run-command invoke `
    --resource-group rg-library-vmss-prod --name vmss-backend-prod --instance-id $id `
    --command-id RunShellScript `
    --scripts @"
set -e
# Java パス確認
JAVA_BIN=\$(which java 2>/dev/null || echo /usr/bin/java)

# env ファイル生成（実際の値で上書き）
mkdir -p /etc/library-app /opt/library-app
cat > /etc/library-app/env << ENVEOF
DB_URL=jdbc:postgresql://${DbPrimaryIp}:5432/librarydb
DB_USERNAME=libraryuser
DB_PASSWORD=\$(az keyvault secret show --vault-name ${KvName} --name db-admin-password --query value -o tsv 2>/dev/null || echo '')
JWT_SIGNING_KEY=\$(az keyvault secret show --vault-name ${KvName} --name jwt-signing-key --query value -o tsv 2>/dev/null || echo '')
AZURE_KEYVAULT_ENDPOINT=${KvUri}
SERVER_PORT=8080
ENVEOF
chmod 600 /etc/library-app/env

# JAR ダウンロード（IMDS トークン使用）
TOKEN=\$(curl -sf -H 'Metadata: true' \
  'http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https%3A%2F%2Fstorage.azure.com%2F' \
  | python3 -c "import sys,json; print(json.load(sys.stdin).get('access_token',''))")
curl -sf -H "Authorization: Bearer \$TOKEN" -H "x-ms-version: 2020-04-08" \
  "https://${StorageAccountName}.blob.core.windows.net/backend-artifacts/library.jar" \
  -o /opt/library-app/library.jar
chown azureuser:azureuser /opt/library-app/library.jar /etc/library-app/env

# systemd サービス更新
sed -i "s|ExecStart=.*|ExecStart=\$JAVA_BIN -jar /opt/library-app/library.jar|" \
  /etc/systemd/system/library-app.service 2>/dev/null || true
systemctl daemon-reload
systemctl restart library-app
sleep 5
systemctl is-active library-app
"@
}
```

> **注意**: このリカバリスクリプトは DB パスワードを Key Vault から取得しようとしますが、初回デプロイ時は `libraryuser` のパスワードが `db-admin-password` シークレットと一致していない場合があります。その場合は直接 `DB_PASSWORD` に値を設定してください。

### 9.4 AGW バックエンドヘルス確認

```powershell
az network application-gateway show-backend-health `
  --name agw-library-vmss-prod --resource-group rg-library-vmss-prod `
  --query "backendAddressPools[].backendHttpSettingsCollection[].servers[].{address:address,health:health}" `
  -o table
```

全サーバーが `Healthy` になったら正常です。

---

## 10. 動作確認

### 10.1 HTTP→HTTPS リダイレクト確認

```powershell
$AgwIp = az network public-ip show `
  --resource-group rg-library-vmss-prod --name pip-agw-prod `
  --query "ipAddress" -o tsv

# HTTP が HTTPS にリダイレクトされることを確認
curl -v "http://$AgwIp" 2>&1 | Select-String "Location|HTTP/"

# HTTPS アクセス（自己署名証明書のため -k が必要）
curl -sk "https://$AgwIp" | Select-String -NotMatch "^$" | Select-Object -First 5
```

### 10.2 バックエンドヘルスチェック

```powershell
$BackendLbIp = az network lb show `
  --resource-group rg-library-vmss-prod --name lb-backend-prod `
  --query "frontendIPConfigurations[0].privateIPAddress" -o tsv

# バックエンド LB 経由でヘルスチェック（VMSS の run-command で確認）
az vmss run-command invoke `
  --resource-group rg-library-vmss-prod --name vmss-frontend-prod --instance-id 0 `
  --command-id RunShellScript `
  --scripts "curl -sf http://${BackendLbIp}:8080/actuator/health" `
  --query "value[0].message" -o tsv
```

期待するレスポンス：
```json
{"status":"UP"}
```

### 10.3 ログイン API の確認

```powershell
# フロントエンド VMSS 経由でログイン API を確認
 az vmss run-command invoke `
  --resource-group rg-library-vmss-prod --name vmss-frontend-prod --instance-id 0 `
  --command-id RunShellScript `
  --scripts "curl -sf -X POST http://${BackendLbIp}:8080/api/auth/login -H 'Content-Type: application/json' -d '{\"username\":\"user01\",\"password\":\"Password@123\"}' | python3 -m json.tool" `
  --query "value[0].message" -o tsv
```

> **ユーザー・ロールについて（フィーチャー 003）**: バックエンド起動時に Flyway が `V003`〜`V006` を自動適用し、`users.role` 列・`loans`・`reservations` テーブルと初期データが作成されます。
> 一般ユーザー `user01`〜`user10`（role=USER）に加え、管理者アカウント `admin`（role=ADMIN）が作成されます（初期パスワードは共通 `Password@123`、運用開始前に変更を推奨）。`admin` でログインすると蔵書追加・他ユーザー貸出履歴・予約管理の管理者メニューが表示されます。

### 10.4 フロントエンド画面確認

まず AGW のパブリック IP を確認します：

```powershell
az network public-ip show `
  --resource-group rg-library-vmss-prod `
  --name pip-agw-prod `
  --query ipAddress -o tsv
```

ブラウザで `https://<上記の IP>` にアクセスし確認します（自己署名証明書の警告は無視）：

- [ ] ログイン画面が表示される
- [ ] `user01` / `Password@123` でログインできる
- [ ] 書籍検索・詳細表示が動作する

### 10.5 監視確認

Azure Portal の Log Analytics Workspace（`law-library-vmss-prod`）で以下を実行：

```kql
Heartbeat
| where TimeGenerated > ago(10m)
| summarize count() by Computer
```

> **注意**: クエリ実行時に結果が返らない場合、DCR（Data Collection Rule）の設定を確認してください。
> 詳細はトラブルシューティングの「`Heartbeat` クエリで結果が返らない」を参照してください。

---

## 11. アプリケーション更新デプロイ

コードを修正して再デプロイする手順です。

### 11.1 ビルドとアーティファクトアップロード

```powershell
# リポジトリルートに移動
cd (git rev-parse --show-toplevel)

# バックエンドビルド
cd backend; mvn package -DskipTests; cd ..

# フロントエンドビルド
cd frontend; npm run build; cd ..

# ストレージにアップロード
$StorageAccountName = az storage account list `
  --resource-group rg-library-vmss-prod --query "[0].name" -o tsv

# バックエンド JAR（ワイルドカードを PowerShell で解決してから渡す）
$JarFile = (Get-ChildItem backend/target/library-*.jar | Select-Object -First 1).FullName
az storage blob upload `
  --account-name $StorageAccountName --container-name backend-artifacts `
  --name library.jar --file $JarFile `
  --auth-mode login --overwrite

# フロントエンド（Windows 標準搭載の tar で tar.gz に固める）
tar -czf "$env:TEMP\frontend.tar.gz" -C frontend/dist .
az storage blob upload `
  --account-name $StorageAccountName --container-name frontend-artifacts `
  --name frontend.tar.gz --file "$env:TEMP\frontend.tar.gz" `
  --auth-mode login --overwrite
```

### 11.2 VMSS インスタンスのリイメージ（ローリングアップデート）

```powershell
# フロントエンド VMSS — Rolling upgrade（upgradePolicy: Rolling）
# アーティファクト更新後に手動でローリングアップグレードを開始
az vmss rolling-upgrade start `
  --resource-group rg-library-vmss-prod --name vmss-frontend-prod

# バックエンド VMSS — Manual upgrade（upgradePolicy: Manual）のため手動リイメージ
az vmss reimage `
  --resource-group rg-library-vmss-prod --name vmss-backend-prod `
  --instance-ids 0
# インスタンス 0 が healthy になったことを確認後にインスタンス 1 をリイメージ
az vmss reimage `
  --resource-group rg-library-vmss-prod --name vmss-backend-prod `
  --instance-ids 1
```

> **注意**: バックエンドはリイメージ後に cloud-init が再実行されます。ストレージへのアクセス（RBAC 伝播済み）が必要です。

---

## 12. ロールバック手順

### 12.1 バックエンドのロールバック

旧バージョンの JAR をストレージにアップロードし直し、インスタンスをリイメージします。

```powershell
# 旧バージョンの JAR をアップロード
az storage blob upload `
  --account-name $StorageAccountName --container-name backend-artifacts `
  --name library.jar --file backend/target/<旧バージョン>.jar `
  --auth-mode login --overwrite

# インスタンスをリイメージ
az vmss reimage `
  --resource-group rg-library-vmss-prod --name vmss-backend-prod `
  --instance-ids 0 1
```

### 12.2 フロントエンドのロールバック

```powershell
# 旧バージョンのフロントエンドをアップロード
az storage blob upload `
  --account-name $StorageAccountName --container-name frontend-artifacts `
  --name frontend.tar.gz --file <旧バージョンの tar.gz> `
  --auth-mode login --overwrite

# ローリングアップグレード
az vmss rolling-upgrade start `
  --resource-group rg-library-vmss-prod --name vmss-frontend-prod
```

### 12.3 インフラのロールバック

```powershell
# 旧バージョンの Bicep に戻してデプロイ
git checkout <旧コミット> -- infra/

# リポジトリルートに戻ってから infra へ移動
cd (git rev-parse --show-toplevel)
cd infra
az deployment sub create `
  --location japaneast `
  --template-file main.bicep `
  --parameters main.bicepparam `
  --parameters tlsCertSecretId=$TlsCertSecretId `
  --name "rollback-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
```

---

## 13. 環境の削除

> **警告**: 以下の手順は本番データを含むすべてのリソースを完全に削除します。実行前に必要なデータのバックアップを取得してください。

### 13.1 削除前の確認

```powershell
# 削除対象リソースグループの全リソースを一覧表示
az resource list --resource-group rg-library-vmss-prod --output table
```

### 13.2 削除前の事前クリーンアップ（VMSS ↔ AGW 循環依存の解消）

> **重要**: フロントエンド VMSS は Application Gateway のバックエンドプールを参照しており、AGW 側も VMSS のネットワークインターフェースを通じて VMSS を参照しています。この循環依存が残ったまま `az group delete` を実行すると `ResourceGroupDeletionBlocked` エラーが発生し、RG 削除がブロックされることがあります。
>
> **解決策**: VMSS 側の AGW バックエンドプール参照を先に空にしてから AGW を削除します。逆順（AGW 先行削除）では `ApplicationGatewayInUseByVirtualMachineScaleSet` エラーになります。

```powershell
# ① VMSS の IP 設定から AGW バックエンドプール参照を空にする
az vmss update `
  --resource-group rg-library-vmss-prod `
  --name vmss-frontend-prod `
  --set "virtualMachineProfile.networkProfile.networkInterfaceConfigurations[0].ipConfigurations[0].applicationGatewayBackendAddressPools=[]"

Write-Host "VMSS の AGW 参照を解除しました"

# ② AGW を削除（所要時間: 2〜5分）
Write-Host "=== AGW 削除中（完了まで数分かかります）==="
az network application-gateway delete `
  --name agw-library-vmss-prod `
  --resource-group rg-library-vmss-prod
Write-Host "AGW 削除完了"
```

> **手順の理由**: AGW は VMSS の NIC を通じてフロントエンドプール (`frontendVmssPool`) を保持しており、VMSS 側の参照を先に切らないと `ApplicationGatewayInUseByVirtualMachineScaleSet` エラーになります。`--set ... =[]` で空配列を設定することで ARM モデルから参照が消え、その後 AGW 削除が通るようになります。

### 13.3 Log Analytics Workspace の削除（RG 削除前）

> **RG 削除前に実施する理由**: RG 削除後は LAW がソフトデリート状態になり、同名 Workspace の再作成に一時 RG 作成・回復・再削除という複数ステップが必要になります。RG が存在する間に削除すれば `--force` 一発で完結します。

```powershell
# --force で即時パージ（7日間のソフトデリート保持期間をスキップ）
az monitor log-analytics workspace delete `
  --resource-group rg-library-vmss-prod `
  --workspace-name law-library-vmss-prod `
  --force `
  --yes
Write-Host "Log Analytics Workspace の削除完了"
```

### 13.4 リソースグループの削除

```powershell
# リソースグループごと一括削除（VM・VMSS・Storage・VNet 等を含む）
# --no-wait でバックグラウンド実行（完了を待たず次の操作へ進める）
az group delete --name rg-library-vmss-prod --yes --no-wait
Write-Host "リソースグループ削除を開始しました（バックグラウンドで処理中）"

# 完了確認（数分〜10分程度かかる）
az group show --name rg-library-vmss-prod --query "properties.provisioningState" -o tsv 2>&1
# 'Deleting' → しばらくすると 'ResourceGroupNotFound' に変われば削除完了
```

### 13.5 Key Vault のパージ（完全削除）

> **注意**: Key Vault はソフトデリート（soft-delete）が有効なため、リソースグループ削除後も **90日間** は「削除済み Vault」として残存します。
>
> さらに **パージ保護（Purge Protection）が有効** な場合は、保持期間中のパージ操作自体が禁止されます（`Operation 'DeletedVaultPurge' is not allowed`）。この場合は以下の制約があります：
> - 保持期間（削除から90日間）が経過するまでパージ不可
> - 同名の Key Vault は保持期間中は再作成不可

```powershell
# パージ保護の有無と自動パージ予定日を確認
az keyvault list-deleted `
  --query "[].{name:name, purgeProtection:properties.purgeProtectionEnabled, scheduledPurge:properties.scheduledPurgeDate}" `
  -o table

# 出力例（KV 名は uniqueString() で環境ごとに異なる。上記コマンドで実際の名前を確認する）:
# Name              ScheduledPurge             PurgeProtection
# ----------------  -------------------------  -----------------
# kv-prod-xxxxxxxx  2026-09-09T04:19:56+00:00                    ← パージ可能（保護なし）
# kv-prod-yyyyyyyy  2026-09-07T08:08:33+00:00  True              ← パージ不可

# パージ保護が無効（PurgeProtection が空）の KV のみパージ可能
# KV 名は uniqueString() で生成されるため毎回異なる。上記リストで確認した名前を使うこと
$KvName = az keyvault list-deleted `
  --query "[?properties.purgeProtectionEnabled == null && starts_with(name, 'kv-prod-')].name | [0]" -o tsv
Write-Host "パージ対象: $KvName"
az keyvault purge --name $KvName --location japaneast
Write-Host "Key Vault のパージ完了"
```

**パージ保護が有効な場合の対処方法**:

1. **再デプロイ時に別名を使う**: `scheduledPurgeDate` までは同名で KV を作成できないため、`main.bicepparam` で異なる KV 名を指定して再デプロイする
2. **保持期間を待つ**: `scheduledPurgeDate` を過ぎると自動的にパージされ、同名の KV が作成可能になる

> **Bicep 設計上の注意**: `infra/modules/keyvault.bicep` では現在 `enablePurgeProtection: false` を設定しており、RG 削除後に同名 KV がソフトデリートされても `az keyvault purge` でパージ可能です。また、KV 名のシード値（`uniqueString` の第2引数）を変更すると別名が生成されるため、パージ不要でフルスクラッチ再構築できます（例: `'v3'` → `'v4'`）。

### 13.6 ローカルの一時ファイル削除

```powershell
# TLS 証明書（PFX ファイル）
Remove-Item -Path "$HOME\library-agw.pfx" -Force -ErrorAction SilentlyContinue

# Windows 証明書ストアから削除（手順 5 で CurrentUser\My に格納済みの自己署名証明書のみ）
# Subject -eq Issuer で自己署名に限定し、CA 署名証明書（本番用等）を誤って削除しないようにしている
Get-ChildItem "Cert:\CurrentUser\My" | Where-Object { $_.Subject -like '*library.example.jp*' -and $_.Issuer -eq $_.Subject } | Remove-Item -Force

# ビルド成果物
Remove-Item -Path "backend/target/" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -Path "frontend/dist/" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -Path "infra/main.json" -Force -ErrorAction SilentlyContinue

Write-Host "ローカル一時ファイルの削除完了"
```

### 13.7 削除完了確認

```powershell
# リソースグループが存在しないことを確認
az group show --name rg-library-vmss-prod 2>&1
# 期待値: ERROR: (ResourceGroupNotFound)

# 削除済み Key Vault がないことを確認（kv-prod-* の名前で残存していないか）
az keyvault list-deleted --query "[?starts_with(name, 'kv-prod-')].{name:name, purge:properties.scheduledPurgeDate}" -o table
# 期待値: 空（何も返らない）
```

---

## 14. トラブルシューティング

| 症状 | 原因 | 対処方法 |
|---|---|---|
| Bicep デプロイが失敗する | 権限不足またはクォータ超過 | `az deployment sub show --name <名前> --query properties.error` でエラー詳細確認 |
| AGW が HTTPS で起動しない | Key Vault 証明書が未登録または AGW MI に権限なし | 手順 6 を再実行。`az keyvault certificate show --vault-name $KvName --name agw-tls-cert` で証明書存在確認 |
| バックエンドが起動しない（cloud-init error） | apt ロック競合または RBAC 伝播待ち | 手順 9.3 の手動リカバリを実行 |
| LB ヘルスプローブが Unhealthy | バックエンドが `8080/actuator/health` に応答しない | `az vmss run-command invoke --scripts "curl -sf http://localhost:8080/actuator/health"` で確認 |
| nginx が起動しない | cloud-init エラー | `tail -50 /var/log/cloud-init-output.log` でエラー内容確認 |
| アーティファクト取得失敗（cloud-init） | RBAC 伝播前に実行 / ストレージに JAR が未アップロード | 15 分以内に再試行（自動）。または手順 9.3 で手動実行 |
| AGW バックエンドが全て Unhealthy | フロント nginx 未起動 | 手順 9.3 のログ確認後、nginx を手動で起動：`az vmss run-command invoke --scripts "systemctl start nginx"` |
| Key Vault へのアクセスが Forbidden | RBAC 未付与またはネットワーク ACL | Key Vault の networkAcls.defaultAction が Deny の場合、自分の IP を追加するか AzureServices bypass を確認 |
| Phase 1 再デプロイ後に KV 証明書操作が Forbidden | `Key Vault Certificates Officer` は Bicep 管理外のため、Phase 1 のたびに再付与が必要 | 手順 6.2 を再実行して権限を付与し 60 秒待機してから再試行 |
| Bicep デプロイが KV ConflictError で失敗 | 同名 Key Vault がソフトデリート状態で残存 | `az keyvault list-deleted -o table` で確認し、`az keyvault recover --name <名前> --location japaneast` で回復してから再デプロイ（パージ保護が有効なため purge は不可） |
| Bicep デプロイが `FirewallPolicyUpdateNotAllowedWhenUpdatingOrDeleting` で失敗 | Firewall Policy が Updating 状態のままデプロイを実行した | 以下のコマンドで `Succeeded` になるまでポーリングしてから再デプロイ：`az network firewall policy show --resource-group rg-library-vmss-prod --name fwpol-library-vmss-prod --query "provisioningState" -o tsv` |
| Bicep デプロイが `DeploymentActive` エラーで失敗 | 直前の失敗デプロイのサブデプロイメント（`firewall` 等）が Active 状態で残存 | `az deployment group list --resource-group rg-library-vmss-prod --query "[?properties.provisioningState=='Running'].name" -o tsv` でアクティブなデプロイを確認し、`az deployment group cancel --resource-group rg-library-vmss-prod --name <名前>` でキャンセルしてから再デプロイ |
| `az keyvault certificate import` が `ForbiddenByConnection` で失敗 | KV の `publicNetworkAccess=Disabled` のためローカルマシンから直接アクセスできない（全環境共通） | 手順 6.3 の①②③に従って一時開放・インポート・復元を実施する |
| Phase 2 デプロイが `OperationNotAllowed: Managed disk storage account type change is not allowed` で失敗 | Phase 1 で作成された DB VM のディスクが `Standard_LRS` なのに Bicep が `Premium_LRS` を指定している（またはその逆） | `az disk list --resource-group rg-library-vmss-prod --query "[?contains(name,'db')].{name:name, sku:sku.name}" -o table` で実際のディスクタイプを確認し、`infra/modules/db-vms.bicep` の `storageAccountType` を一致させてから再デプロイ |
| `az keyvault certificate import` が `ForbiddenByFirewall` で失敗 | 社内プロキシや VPN 環境では `api.ipify.org` で取得した IP と実際の送信元 IP が異なる場合がある | `ForbiddenByFirewall` エラーに含まれる `Client address` の IP を `az keyvault network-rule add` で追加する。IP が毎回変わる場合は `--default-action Allow` で全開放してインポートする（詳細は下記参照） |
| バックエンドが `Unable to access jarfile /opt/library-app/library.jar` で繰り返し再起動する | VMSS を再作成すると SystemAssigned Managed Identity の Principal ID が変わり、以前付与した Storage Blob Data Reader ロールが古い Principal ID に残存する | 手順 9.3 の手動 JAR ダウンロードを実行、または `az vmss show --query identity.principalId` で現在の Principal ID を確認し `az role assignment create --role "Storage Blob Data Reader"` で再付与してから VMSS を reimage |
| Storage Account への RBAC アクセスが `AuthorizationFailed` または az storage blob コマンドが失敗する | `publicNetworkAccess: Disabled`（Azure Policy 等で自動設定）かつ VNet サービスエンドポイント未設定 | `az storage account update --name <SA名> --public-network-access Enabled` で一時開放。恒久対応は `infra/modules/storage.bicep` に `publicNetworkAccess: 'Enabled'` を明示追加して再デプロイ |
| DB VM に `postgresql-16` がインストールされない（cloud-init 失敗） | Ubuntu 22.04 LTS のデフォルトリポジトリには `postgresql-16` が含まれず、`apt-get install postgresql-16` が失敗する | PGDG（PostgreSQL Global Development Group）公式リポジトリを追加してからインストールする必要がある。`infra/modules/db-vms.bicep` の cloud-init `packages` に `postgresql-16` を指定するだけでは不十分で、`runcmd` で PGDG リポジトリ追加コマンドを先に実行する必要がある。手動インストール手順は `scripts/db-setup-postgres.sh` を参照 |
| Flyway マイグレーション `V001` が `permission denied for schema public` で失敗する | PostgreSQL 15 以降は public スキーマへのデフォルト書き込み権限が削除された | DB VM で `sudo -u postgres psql librarydb -c "GRANT ALL ON SCHEMA public TO libraryuser; GRANT ALL ON ALL TABLES IN SCHEMA public TO libraryuser; ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO libraryuser;"` を実行してから library-app を再起動 |
| Flyway マイグレーション `V001` が `text search configuration "japanese" does not exist` で失敗する | `V001__create_tables.sql` 内で `to_tsvector('japanese', ...)` を使用しているが、PostgreSQL 標準では "japanese" テキスト検索設定は存在しない | `V001__create_tables.sql` 内の `to_tsvector('japanese', title)` を `to_tsvector('simple', title)` に変更してからバックエンド JAR を再ビルド・再デプロイする（日本語形態素解析が必要な場合は別途 `pgroonga` または `pg_bigm` 拡張のインストールが必要） |
| `Heartbeat` クエリで結果が返らない（Log Analytics Workspace） | AMA (Azure Monitor Agent) は動作していても DCR（Data Collection Rule）がリソースに関連付けられていないと LAW にデータを送信しない | `az monitor data-collection rule list --resource-group <RG名>` で DCR が存在するか確認する。存在しない場合は REST API 経由で作成し (`az rest --method PUT`) 、各 VMSS・VM に `az monitor data-collection rule association create` で関連付ける。Bicep 恒久対応として `infra/modules/monitoring.bicep` に DCR リソース定義を追加し `infra/modules/dcr-associations.bicep` で関連付けを管理する |
| バックエンドが `Connection to 10.1.2.5:5432 refused` で起動失敗する（フルスクラッチ再デプロイ後） | DB VM の `postgresql.conf` の `listen_addresses = 'localhost'` がデフォルトのためリモート接続を拒否。また `pg_hba.conf` にバックエンドサブネット（`10.1.1.0/24`）のエントリがない | `infra/modules/db-vms.bicep` の cloud-init に `listen_addresses='*'` 変更と `pg_hba.conf` バックエンドサブネット追加を組み込み済み（再デプロイ後は自動適用）。既存 VM への即時対応は §4.7 手動リカバリを参照 |
| `az vm run-command invoke --scripts @"..."@` でシェルスクリプトの引用符が破損する | Azure CLI が `@"..."@` 内の二重引用符を JSON エンコードする際にネストして `sed` 等のコマンドが壊れる | `@'...'@`（シングルクォート here-string）でスクリプトを変数に格納し、Base64 エンコードして `--scripts "echo $b64 | base64 -d | bash"` の形式で渡す（§4.7 手動リカバリ参照） |
| オートスケールで追加された新規 VMSS インスタンスで `library-app` が起動しない（`inactive`） | VMSS の `customData`（cloud-init）が現在のモデルに含まれていない、または VMSS システム割り当て MSI が Key Vault Secrets User ロールを持っていないため、cloud-init が KV シークレットを取得できず `/etc/library-app/env` が空（0 バイト）のまま | (1) VMSS のシステム割り当て MSI に KV Secrets User ロールを付与: `az role assignment create --role "Key Vault Secrets User" --assignee-object-id <VMSS_SYSTEM_MSI_PRINCIPAL_ID> --scope <KV_RESOURCE_ID>`。(2) 新規インスタンスに `scripts/setup-env-only.sh` を run-command で実行して env を設定する。今後のスケールアウト後は `deploy-phase3-aiops.ps1` 等から同スクリプトを自動実行するか、VMSS の customData を更新するかのいずれかで対応する |

### ログ確認コマンド集

```powershell
# バックエンド cloud-init ログ
az vmss run-command invoke `
  --resource-group rg-library-vmss-prod --name vmss-backend-prod --instance-id 0 `
  --command-id RunShellScript `
  --scripts "tail -100 /var/log/cloud-init-output.log" `
  --query "value[0].message" -o tsv

# バックエンドアプリログ
az vmss run-command invoke `
  --resource-group rg-library-vmss-prod --name vmss-backend-prod --instance-id 0 `
  --command-id RunShellScript `
  --scripts "journalctl -u library-app -n 50 --no-pager" `
  --query "value[0].message" -o tsv

# フロントエンド nginx エラーログ
az vmss run-command invoke `
  --resource-group rg-library-vmss-prod --name vmss-frontend-prod --instance-id 0 `
  --command-id RunShellScript `
  --scripts "tail -30 /var/log/nginx/error.log" `
  --query "value[0].message" -o tsv
```

---

## 15. 付録

### A. デプロイチェックリスト

| # | 確認項目 | 完了 |
|---|---|---|
| 1 | Azure CLI でサインイン、対象サブスクリプション設定済み | ☐ |
| 2 | リソースプロバイダー 8 件の登録確認 | ☐ |
| 3 | シークレット 3 件（JWT_SIGNING_KEY / DB_ADMIN_PASSWORD / VMSS_ADMIN_PASSWORD）を環境変数に設定（任意で ALERT_EMAIL も） | ☐ |
| 4 | バックエンド JAR ビルド成功（`mvn package -DskipTests`） | ☐ |
| 5 | フロントエンドビルド成功（`npm run build`） | ☐ |
| 6 | ストレージ bootstrap デプロイ完了 | ☐ |
| 7 | ストレージへ JAR・frontend.tar.gz アップロード完了 | ☐ |
| 8 | Phase 1 Bicep デプロイ完了（HTTP のみ） | ☐ |
| 9 | AGW パブリック IP を確認し TLS 証明書（PFX）を生成 | ☐ |
| 10 | Key Vault Certificates Officer ロールを自分に付与 | ☐ |
| 11 | `agw-tls-cert` を Key Vault にインポート完了 | ☐ |
| 12 | Phase 2 Bicep デプロイ完了（HTTPS 有効） | ☐ |
| 13 | フロントエンド・バックエンド cloud-init `status: done` 確認 | ☐ |
| 14 | AGW バックエンドヘルス `Healthy` 確認 | ☐ |
| 15 | `https://<AGW IP>` でログイン画面表示 | ☐ |
| 16 | `user01` / `Password@123` でログイン成功 | ☐ |
| 17 | Log Analytics でハートビート記録確認 | ☐ |

### B. 参考リンク

- [Azure CLI ドキュメント](https://learn.microsoft.com/cli/azure/)
- [Bicep ドキュメント](https://learn.microsoft.com/azure/azure-resource-manager/bicep/)
- [Application Gateway と Key Vault 統合](https://learn.microsoft.com/azure/application-gateway/key-vault-certs)
- [Azure Monitor Agent](https://learn.microsoft.com/azure/azure-monitor/agents/azure-monitor-agent-overview)
- [VMSS 管理](https://learn.microsoft.com/azure/virtual-machine-scale-sets/)
- [pg_auto_failover](https://pg-auto-failover.readthedocs.io/)

### C. 改訂履歴

| バージョン | 日付 | 変更内容 |
|---|---|---|
| 1.0 | 2025-07 | 初版作成 |
| 1.1 | 2026-06 | Hub→Spoke Peering 追加、トラブルシューティング拡充 |
| 1.2 | 2026-06-05 | 全面改訂。2 フェーズデプロイ（HTTP→HTTPS）・TLS 証明書手順追加・backend cloud-init IMDS 化対応・SSH/SCP 依存を az vmss run-command に置換・再現性のある手順に整理 |
| 1.3 | 2026-06-08 | トラブルシューティング拡充：PostgreSQL 16 PGDG リポジトリ必要問題・public スキーマ権限問題（PG 15+）・Flyway `japanese` テキスト検索設定不在問題を追記。`V001__create_tables.sql` の `to_tsvector` を `'japanese'` → `'simple'` に変更。Storage Account `publicNetworkAccess: 'Enabled'` を `storage.bicep` に明示追加 |
| 1.4 | 2026-06-09 | トラブルシューティング拡充：DCR（Data Collection Rule）未設定による Heartbeat 未送信問題を追記。`monitoring.bicep` に DCR リソース定義追加・`dcr-associations.bicep` 新規追加（Bicep 恒久対応）。手順 10.5 に DCR 未設定時の注意事項を追記 |
| 1.5 | 2026-06-08 | 「§13 環境の削除」を新規追加。Key Vault ソフトデリート（purge）・Log Analytics Workspace ソフトデリート（force-delete）・ローカル一時ファイル削除・削除完了確認手順を記載 |
| 1.6 | 2026-06-09 | `keyvault.bicep` の `enablePurgeProtection: false` に変更・KV 名シード値を `'v3'` に変更（フルスクラッチ再構築時の同名 KV 競合を回避）。§7 Phase 2 に `deployDbVms` パラメータの説明を追記 |
| 1.7 | 2026-06-09 | §13.2「削除前の事前クリーンアップ（VMSS ↔ AGW 循環依存の解消）」を新規追加。DCR アソシエーション削除・VMSS から AGW バックエンドプール参照削除の手順を追加し、`ResourceGroupDeletionBlocked` エラーを事前に回避する |
| 1.8 | 2026-06-11 | §4.7 手動リカバリコマンドを Base64 経由方式に修正（`@"..."@` の引用符破損問題を回避）。§14 トラブルシューティングに PostgreSQL リモート接続拒否・`az vm run-command` 引用符破損問題を追記。`infra/modules/db-vms.bicep` の cloud-init に `listen_addresses='*'` および `pg_hba.conf` バックエンドサブネット設定を追加（恒久対応）。§6.3 KV 証明書インポートの伝播待ち時間を 30 秒 → 60 秒に修正 |
| 1.9 | 2026-06-23 | §14 トラブルシューティングに「スケールアウト後の新規インスタンスで library-app が起動しない」問題を追記。VMSS システム割り当て MSI への KV Secrets User ロール付与が必要なことを記載。`infra/modules/chaos-studio.bicep` の US1 VM Stop 実験の instances および US3 DB Stop 実験の Shutdown-1.0 capability 登録追加。`infra/deploy-phase3-aiops.ps1` に backendVmssInstanceIds 自動取得ロジックを追加 |
| 1.10 | 2026-08-17 | フィーチャー 003（ユーザーロール・貸出履歴・予約）対応。アプリケーションに一般/管理者ロール、貸出履歴閲覧、予約機能を追加（フロントは MUI マテリアルデザイン）。DB マイグレーション `V003`〜`V006` を追加（Flyway が起動時自動適用）し、管理者アカウント `admin` をシード。デプロイ手順（インフラ・ビルド・シークレット）に変更なし。§10.3 に管理者アカウントの注記を追加 |

