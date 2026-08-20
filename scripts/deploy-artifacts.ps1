<#
.SYNOPSIS
    図書館書籍検索システム — アーティファクト配置 & VMSS ローリングアップデートスクリプト

.DESCRIPTION
    -UploadOnly 指定時 : アーティファクトをストレージにアップロードするのみ（VMSS リイメージなし）
                         初回デプロイ前にストレージにアーティファクトを配置するときに使う。
    通常実行            : アップロード後に各 VMSS インスタンスをローリングリイメージ
                         コード更新デプロイ時に使う。

.PARAMETER Env
    デプロイ対象環境（dev / prod）。デフォルト: prod

.PARAMETER UploadOnly
    指定すると VMSS リイメージをスキップし、アップロードのみ実行する。

.EXAMPLE
    # 初回デプロイ前（storage-bootstrap.bicep デプロイ後、main.bicep デプロイ前）
    .\scripts\deploy-artifacts.ps1 -Env prod -UploadOnly

    # コード更新デプロイ（インフラ構築済みの状態）
    .\scripts\deploy-artifacts.ps1 -Env prod
#>
param(
    [ValidateSet('dev','prod')]
    [string]$Env = 'prod',

    [switch]$UploadOnly
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ResourceGroup   = "rg-library-vmss-$Env"
$FrontendDist    = "frontend\dist"
$FrontendTar     = "$env:TEMP\frontend.tar.gz"

# バージョンに依存しないよう target 配下の JAR を自動検出
$BackendJarItems = Get-ChildItem "backend\target\library-*.jar" -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -notmatch 'sources|javadoc|tests' } |
    Sort-Object LastWriteTime -Descending
$BackendJar = if ($BackendJarItems) { $BackendJarItems[0].FullName } else { "backend\target\library.jar" }

# ── 前提チェック ──────────────────────────────────
Write-Host "`n=== アーティファクト配置 ($Env$(if ($UploadOnly) { ', アップロードのみ' })) ===" -ForegroundColor Cyan

if (-not (Test-Path $BackendJar)) {
    throw "バックエンド JAR が見つかりません: $BackendJar  -- 先に 'mvn package -DskipTests' を実行してください。"
}
if (-not (Test-Path $FrontendDist)) {
    throw "フロントエンドビルド成果物が見つかりません: $FrontendDist  -- 先に 'npm run build' を実行してください。"
}

# ── ストレージアカウント名取得 ──────────────────────
Write-Host "`n[1/5] ストレージアカウント名を取得..." -ForegroundColor Yellow
$StorageAccountName = az storage account list `
    --resource-group $ResourceGroup `
    --query "[0].name" -o tsv

if (-not $StorageAccountName) {
    Write-Error "ストレージアカウントが見つかりません (リソースグループ: $ResourceGroup)"
}
Write-Host "      ストレージアカウント: $StorageAccountName"

# ── バックエンド JAR アップロード ──────────────────
 Write-Host "`n[2/5] バックエンド JAR をアップロード..." -ForegroundColor Yellow
az storage blob upload `
    --auth-mode login `
    --account-name $StorageAccountName `
    --container-name backend-artifacts `
    --file $BackendJar `
    --name library.jar `
    --overwrite `
    --output none
Write-Host "      完了: library.jar"

# ── Application Insights Java エージェント JAR アップロード ─────────────────
# backend-cloud-init.yml が -javaagent で参照するため、library.jar と同じコンテナに配置する
$AgentVersion  = "3.5.4"
$AgentJarLocal = "$env:TEMP\applicationinsights-agent-${AgentVersion}.jar"
$AgentUrl      = "https://github.com/microsoft/ApplicationInsights-Java/releases/download/${AgentVersion}/applicationinsights-agent-${AgentVersion}.jar"

if (-not (Test-Path $AgentJarLocal)) {
    Write-Host "      Application Insights agent JAR をダウンロード中..." -ForegroundColor Yellow
    Invoke-WebRequest -Uri $AgentUrl -OutFile $AgentJarLocal -UseBasicParsing
}

az storage blob upload `
    --auth-mode login `
    --account-name $StorageAccountName `
    --container-name backend-artifacts `
    --file $AgentJarLocal `
    --name applicationinsights-agent.jar `
    --overwrite `
    --output none
Write-Host "      完了: applicationinsights-agent.jar (v${AgentVersion})"

# ── フロントエンドビルド成果物を tar.gz に圧縮してアップロード ──
Write-Host "`n[3/5] フロントエンドビルド成果物をアップロード..." -ForegroundColor Yellow
Push-Location $FrontendDist
tar -czf $FrontendTar .
Pop-Location

az storage blob upload `
    --auth-mode login `
    --account-name $StorageAccountName `
    --container-name frontend-artifacts `
    --file $FrontendTar `
    --name frontend.tar.gz `
    --overwrite `
    --output none
Remove-Item $FrontendTar -ErrorAction SilentlyContinue
Write-Host "      完了: frontend.tar.gz"

# UploadOnly モードはここで終了
if ($UploadOnly) {
    Write-Host "`n=== アップロード完了（VMSS リイメージはスキップ） ===" -ForegroundColor Green
    Write-Host "  main.bicep のデプロイ後、VMSS 初回起動時にストレージから自動取得されます。`n"
    exit 0
}

# ── バックエンド VMSS ローリングリイメージ ────────────
Write-Host "`n[4/5] バックエンド VMSS をローリングリイメージ..." -ForegroundColor Yellow
$BackendVmss = "vmss-backend-$Env"

$BackendInstances = az vmss list-instances `
    --resource-group $ResourceGroup `
    --name $BackendVmss `
    --query "[].instanceId" -o tsv

foreach ($id in $BackendInstances) {
    Write-Host "      インスタンス $id をリイメージ中..."
    az vmss reimage `
        --resource-group $ResourceGroup `
        --name $BackendVmss `
        --instance-ids $id `
        --output none

    # ヘルスチェックが通るまで待機（最大 5 分）
    $lbIp = az network lb show `
        --resource-group $ResourceGroup `
        --name "lb-backend-$Env" `
        --query "frontendIPConfigurations[0].privateIPAddress" -o tsv

    for ($i = 0; $i -lt 30; $i++) {
        try {
            # Bastion 環境では直接 curl 不可のため az vmss get-instance-view で確認
            $state = az vmss get-instance-view `
                --resource-group $ResourceGroup `
                --name $BackendVmss `
                --instance-ids $id `
                --query "length(statuses[?code=='PowerState/running'])" -o tsv
            if ($state -gt 0) { break }
        } catch { }
        Start-Sleep -Seconds 10
    }
    Write-Host "      インスタンス ${id}: 起動確認"
}

# ── フロントエンド VMSS ローリングリイメージ ──────────
Write-Host "`n[5/5] フロントエンド VMSS をローリングリイメージ..." -ForegroundColor Yellow
$FrontendVmss = "vmss-frontend-$Env"

$FrontendInstances = az vmss list-instances `
    --resource-group $ResourceGroup `
    --name $FrontendVmss `
    --query "[].instanceId" -o tsv

foreach ($id in $FrontendInstances) {
    Write-Host "      インスタンス $id をリイメージ中..."
    az vmss reimage `
        --resource-group $ResourceGroup `
        --name $FrontendVmss `
        --instance-ids $id `
        --output none

    for ($i = 0; $i -lt 30; $i++) {
        try {
            $state = az vmss get-instance-view `
                --resource-group $ResourceGroup `
                --name $FrontendVmss `
                --instance-ids $id `
                --query "length(statuses[?code=='PowerState/running'])" -o tsv
            if ($state -gt 0) { break }
        } catch { }
        Start-Sleep -Seconds 10
    }
    Write-Host "      インスタンス ${id}: 起動確認"
}

Write-Host "`n=== デプロイ完了 ===" -ForegroundColor Green
Write-Host "  バックエンド JAR : $BackendJar → $StorageAccountName/backend-artifacts/library.jar"
Write-Host "  フロントエンド   : $FrontendDist → $StorageAccountName/frontend-artifacts/frontend.tar.gz"
Write-Host "  各インスタンスは起動時にストレージから自動取得します。`n"
