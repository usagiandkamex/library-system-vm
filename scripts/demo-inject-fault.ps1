<#
.SYNOPSIS
    AIOps / SRE Agent デモ用障害注入スクリプト
.DESCRIPTION
    Chaos Studio または直接 Azure CLI コマンドでデモシナリオに応じた障害を注入します。
    ⚠ 障害注入スコープは rg-library-vmss-prod に限定されています。
    ⚠ rg-sre-shared-prod (SRE Agent) への注入は絶対に行わないこと。
.PARAMETER Scenario
    実行するシナリオを指定します。
    us1-backend-stop  : バックエンド VMSS 1 インスタンスを停止（US1）
    us2-cpu-pressure  : バックエンド VMSS に CPU 高負荷を注入（US2）
    us3-db-stop           : DB プライマリ VM を停止（US3）
    us5-memory-pressure   : バックエンド VMSS にメモリ高負荷を注入（US5）
    us6-network-delay     : バックエンド VMSS にネットワーク遅延を注入（US6）
    us8-combined-pressure : CPU + メモリ高負荷を同時注入（US8 E2E デモ用）
.PARAMETER ResourceGroup
    障害注入対象のリソースグループ（既定: rg-library-vmss-prod）
.PARAMETER DryRun
    実際の障害注入を行わず操作内容のみ表示します
.EXAMPLE
    .\demo-inject-fault.ps1 -Scenario us1-backend-stop -DryRun
    .\demo-inject-fault.ps1 -Scenario us1-backend-stop
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('us1-backend-stop', 'us2-cpu-pressure', 'us3-db-stop', 'us5-memory-pressure', 'us6-network-delay', 'us8-combined-pressure')]
    [string]$Scenario,

    [string]$ResourceGroup = "rg-library-vmss-prod",

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# ────────────────────────────────────────────────────────────────────────────
# 安全ガード: rg-sre-shared-prod への注入を絶対に禁止
# ────────────────────────────────────────────────────────────────────────────
if ($ResourceGroup -eq "rg-sre-shared-prod") {
    throw "セキュリティエラー: rg-sre-shared-prod への障害注入は禁止されています。"
}

function Write-Info  { param([string]$m) Write-Host "  [INFO]  $m" -ForegroundColor Cyan }
function Write-Warn  { param([string]$m) Write-Host "  [WARN]  $m" -ForegroundColor Yellow }
function Write-Ok    { param([string]$m) Write-Host "  [OK]    $m" -ForegroundColor Green }

function Start-ChaosExperiment {
    param([string]$ExperimentName)
    $subId = az account show --query "id" -o tsv
    $url = "https://management.azure.com/subscriptions/$subId/resourceGroups/$ResourceGroup/providers/Microsoft.Chaos/experiments/$ExperimentName/start?api-version=2023-11-01"
    if ($DryRun) {
        Write-Warn "DryRun: POST $url"
    } else {
        az rest --method POST --url $url --output none
        Write-Ok "実験を開始しました: $ExperimentName"
    }
}

function Stop-ChaosExperiment {
    param([string]$ExperimentName)
    $subId = az account show --query "id" -o tsv
    $url = "https://management.azure.com/subscriptions/$subId/resourceGroups/$ResourceGroup/providers/Microsoft.Chaos/experiments/$ExperimentName/cancel?api-version=2023-11-01"
    az rest --method POST --url $url --output none 2>$null
}

# ────────────────────────────────────────────────────────────────────────────
# シナリオ確認プロンプト
# ────────────────────────────────────────────────────────────────────────────
Write-Host ""
Write-Host "======================================================" -ForegroundColor Yellow
Write-Host "  AIOps デモ 障害注入スクリプト" -ForegroundColor Yellow
Write-Host "======================================================" -ForegroundColor Yellow
Write-Host "  シナリオ      : $Scenario" -ForegroundColor Yellow
Write-Host "  対象 RG       : $ResourceGroup" -ForegroundColor Yellow
Write-Host "  DryRun モード : $DryRun" -ForegroundColor Yellow
Write-Host "======================================================" -ForegroundColor Yellow

if (-not $DryRun) {
    $confirm = Read-Host "`n⚠ 実際の障害を注入します。続行しますか？ (yes/no)"
    if ($confirm -ne "yes") {
        Write-Host "キャンセルしました。" -ForegroundColor Gray
        exit 0
    }
}

Write-Host ""

# ────────────────────────────────────────────────────────────────────────────
# シナリオ: us1-backend-stop — バックエンド VMSS 1 インスタンスを停止
# ────────────────────────────────────────────────────────────────────────────
if ($Scenario -eq 'us1-backend-stop') {
    Write-Info "US1: バックエンド VMSS インスタンスを 1 台停止します"
    Write-Info "Chaos Studio 実験 exp-backend-vm-stop-prod を使用"

    if ($DryRun) {
        Write-Warn "DryRun: Start-ChaosExperiment exp-backend-vm-stop-prod"
        Write-Warn "DryRun: 実行後 SRE Agent ダッシュボード → Incidents で確認"
    } else {
        Start-ChaosExperiment -ExperimentName "exp-backend-vm-stop-prod"

        Write-Host ""
        Write-Host "次の確認ステップ (tests/e2e/us1-incident-detection-test.md を参照):" -ForegroundColor Cyan
        Write-Host "  1. SRE Agent ダッシュボード → Incidents で 5 分以内にインシデント起票"
        Write-Host "  2. RCA サマリーの表示確認"
        Write-Host "  3. 推奨ランブックの提示確認"
    }
}

# ────────────────────────────────────────────────────────────────────────────
# シナリオ: us2-cpu-pressure — バックエンド VMSS に CPU 高負荷を注入
# ────────────────────────────────────────────────────────────────────────────
elseif ($Scenario -eq 'us2-cpu-pressure') {
    Write-Info "US2: バックエンド VMSS に CPU 高負荷を注入します（10 分間）"
    Write-Info "Chaos Studio 実験 exp-backend-cpu-pressure-prod を使用"
    Write-Warn "enableAgentBasedFaults=true でデプロイ済みであることを確認してください"

    if ($DryRun) {
        Write-Warn "DryRun: Start-ChaosExperiment exp-backend-cpu-pressure-prod"
        Write-Warn "DryRun: 実行後 Application Insights → パフォーマンス で確認"
    } else {
        Start-ChaosExperiment -ExperimentName "exp-backend-cpu-pressure-prod"

        Write-Host ""
        Write-Host "次の確認ステップ (tests/e2e/us2-performance-diagnosis-test.md を参照):" -ForegroundColor Cyan
        Write-Host "  1. Application Insights → 調査 → パフォーマンス でレスポンスタイム上昇"
        Write-Host "  2. SRE Agent による劣化箇所特定"
        Write-Host "  3. 推奨対応策の提示確認"
    }
}

# ────────────────────────────────────────────────────────────────────────────
# シナリオ: us3-db-stop — DB プライマリ VM を停止
# ────────────────────────────────────────────────────────────────────────────
elseif ($Scenario -eq 'us3-db-stop') {
    Write-Info "US3: DB プライマリ VM (vm-db-primary-prod) を停止します"
    Write-Info "Chaos Studio 実験 exp-db-primary-stop-prod を使用"
    Write-Warn "pg_auto_failover が正常に設定済みであることを確認してください"

    if ($DryRun) {
        Write-Warn "DryRun: Start-ChaosExperiment exp-db-primary-stop-prod"
        Write-Warn "DryRun: 実行後 pg_auto_failover のフェイルオーバーを確認"
    } else {
        Start-ChaosExperiment -ExperimentName "exp-db-primary-stop-prod"

        Write-Host ""
        Write-Host "次の確認ステップ (tests/e2e/us3-db-failover-test.md を参照):" -ForegroundColor Cyan
        Write-Host "  1. SRE Agent インシデント起票（DB ハートビート断絶）"
        Write-Host "  2. pg_auto_failover によるスタンバイへの切り替え確認"
        Write-Host "  3. 書籍検索 API が継続稼働していること"
    }
}

# ────────────────────────────────────────────────────────────────────────────
# シナリオ: us6-network-delay — バックエンド VMSS にネットワーク遅延を注入
# ────────────────────────────────────────────────────────────────────────────
elseif ($Scenario -eq 'us5-memory-pressure') {
    Write-Info "US5: バックエンド VMSS にメモリ高負荷を注入します（15 分間、使用率 90%）"
    Write-Info "Chaos Studio 実験 exp-backend-memory-pressure-prod を使用"
    Write-Warn "enableAgentBasedFaults=true でデプロイ済みであることを確認してください"
    Write-Warn "Standard_D2s_v3 (8 GB RAM) を想定: 圧力注入後の空き容量 ≈ 800 MB → 静的しきい値 512 MB に近接"

    if ($DryRun) {
        Write-Warn "DryRun: Start-ChaosExperiment exp-backend-memory-pressure-prod"
        Write-Warn "DryRun: 実行後 alert-memory-dynamic-prod が発報し"
        Write-Warn "DryRun: alert-memory-static-prod も発報することを確認"
    } else {
        Start-ChaosExperiment -ExperimentName "exp-backend-memory-pressure-prod"

        Write-Host ""
        Write-Host "次の確認ステップ:" -ForegroundColor Cyan
        Write-Host "  1. Azure Monitor → アラート で alert-memory-dynamic-prod が Fired になること"
        Write-Host "  2. SRE Agent がインシデントを起票し、メモリ不足の根本原因を分析すること"
        Write-Host "  3. Log Analytics: Perf | where CounterName == 'Available MBytes' で空き容量の推移を確認"
        Write-Host "  4. CPU と同時に注入するには us2-cpu-pressure を別ターミナルで並行実行してください"
    }
}

# ────────────────────────────────────────────────────────────────────────────
# シナリオ: us6-network-delay — バックエンド VMSS にネットワーク遅延を注入
# ────────────────────────────────────────────────────────────────────────────
elseif ($Scenario -eq 'us6-network-delay') {
    Write-Info "US6: バックエンド VMSS にネットワーク遅延 2000ms を注入します（10 分間）"
    Write-Info "Chaos Studio 実験 exp-api-network-delay-prod を使用"
    Write-Warn "enableAgentBasedFaults=true でデプロイ済みであることを確認してください"

    if ($DryRun) {
        Write-Warn "DryRun: Start-ChaosExperiment exp-api-network-delay-prod"
        Write-Warn "DryRun: 実行後 alert-api-response-dynamic-prod が発報し"
        Write-Warn "DryRun: alert-api-response-static-prod が発報しないことを確認"
    } else {
        Start-ChaosExperiment -ExperimentName "exp-api-network-delay-prod"

        Write-Host ""
        Write-Host "次の確認ステップ (tests/e2e/us6-dynamic-alert-test.md を参照):" -ForegroundColor Cyan
        Write-Host "  1. alert-api-response-dynamic-prod が Fired になること"
        Write-Host "  2. alert-api-response-static-prod が Fired にならないこと"
        Write-Host "  3. Azure Portal グラフで動的しきい値の青い許容帯域を確認"
    }
}

# ────────────────────────────────────────────────────────────────────────────
# シナリオ: us8-combined-pressure — CPU + メモリ高負荷を同時注入（US8 E2E デモ用）
# ────────────────────────────────────────────────────────────────────────────
elseif ($Scenario -eq 'us8-combined-pressure') {
    Write-Info "US8: バックエンド VMSS 全インスタンスに CPU（95%・10 分）とメモリ（90%・15 分）を同時注入します"
    Write-Info "方式: az vmss run-command + stress-ng (nohup/disown でシェル終了後も継続)"

    $vmss      = "vmss-backend-prod"
    $injectCmd = "if ! command -v stress-ng &>/dev/null; then apt-get install -y stress-ng >/dev/null 2>&1; fi; " +
                 "nohup stress-ng --cpu 0 --cpu-load 95 --timeout 600 >/tmp/cpu-stress.log 2>&1 & disown; " +
                 "nohup stress-ng --vm 1 --vm-bytes 90% --timeout 900 >/tmp/mem-stress.log 2>&1 & disown; " +
                 "echo inject_ok"

    $ids = (az vmss list-instances -g $ResourceGroup -n $vmss `
        --query "[].instanceId" -o tsv 2>&1) -split "`n" | Where-Object { $_ -match '^\d+$' }

    if ($DryRun) {
        Write-Warn "DryRun: 対象インスタンス: $($ids -join ', ')"
        Write-Warn "DryRun: 各インスタンスに stress-ng CPU 95% (600s) + VM 90% (900s) を投入"
        Write-Warn "DryRun: CPU アラート（約 5〜6 分）+ メモリアラート（約 15〜20 分）が発報予定"
    } else {
        foreach ($id in $ids) {
            Write-Info "inst$id に CPU + メモリ ストレス投入中..."
            az vmss run-command invoke -g $ResourceGroup -n $vmss `
                --instance-id $id --command-id RunShellScript `
                --scripts $injectCmd `
                --query "value[0].message" -o tsv 2>&1
        }
        Write-Ok "全インスタンスへの注入完了。CPU アラート ≈5〜6 分後、メモリアラート ≈15〜20 分後"

        Write-Host ""
        Write-Host "次の確認ステップ (Section 4.1 を参照):" -ForegroundColor Cyan
        Write-Host "  1. Azure Monitor → アラート で CPU + メモリアラートが Fired になること"
        Write-Host "  2. SRE Agent ダッシュボード → Incidents で複合インシデントが起票されること（3〜5 分後）"
        Write-Host "  3. VMSS スケールアウト（CPU トリガー・標準オートスケール）が発動すること（5〜7 分後）"
        Write-Host "  4. CPU 圧力終了（10 分）→ CPU 正常化 → VMSS スケールイン"
        Write-Host "  5. メモリ圧力終了（15 分）→ メモリ正常化 → SRE Agent インシデント Mitigated"
    }
}

Write-Host ""
Write-Ok "シナリオ '$Scenario' の処理が完了しました"
