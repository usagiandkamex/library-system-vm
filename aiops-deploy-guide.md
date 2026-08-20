# AIOps / SRE Agent デモ環境 — Azure デプロイ・運用手順書

**バージョン**: 1.1  
**対象環境**: Microsoft Azure (SRE Agent: eastus2 / 監視対象: Japan East)  
**最終更新**: 2026-06-23  
**分類**: 公開  
**前提**: 図書館書籍検索システムが [deploy-guide.md](deploy-guide.md) の手順でデプロイ済みであること

---

## 目次

- [AIOps / SRE Agent デモ環境 — Azure デプロイ・運用手順書](#aiops--sre-agent-デモ環境--azure-デプロイ運用手順書)
  - [目次](#目次)
  - [1. システム概要](#1-システム概要)
    - [1.1 AIOps デモ環境の構成](#11-aiops-デモ環境の構成)
    - [1.2 デモ環境アーキテクチャ](#12-デモ環境アーキテクチャ)
    - [1.3 デプロイフロー概要](#13-デプロイフロー概要)
  - [2. 前提条件](#2-前提条件)
    - [2.1 必要なツール](#21-必要なツール)
    - [2.2 Azure 権限](#22-azure-権限)
    - [2.3 既存リソースの確認](#23-既存リソースの確認)
    - [2.4 リソースプロバイダーの確認](#24-リソースプロバイダーの確認)
  - [3. 構築手順](#3-構築手順)
    - [3.1 Azure サインインとリソースプロバイダー登録](#31-azure-サインインとリソースプロバイダー登録)
    - [3.3 Phase 2: SRE Agent + RBAC デプロイ](#33-phase-2-sre-agent--rbac-デプロイ)
      - [3.3.1 SRE Agent 用 RG の作成](#331-sre-agent-用-rg-の作成)
      - [3.3.2 既存リソースの ID を取得](#332-既存リソースの-id-を取得)
      - [3.3.3 SRE Agent の作成（Azure Portal 手動操作）](#333-sre-agent-の作成azure-portal-手動操作)
      - [3.3.4 RBAC ロール割り当て（クロス RG）](#334-rbac-ロール割り当てクロス-rg)
      - [3.3.5 Phase 2 完了確認](#335-phase-2-完了確認)
    - [3.4 Phase 3: アラートルール + VMSS 標準オートスケーリング設定](#34-phase-3-アラートルール--vmss-標準オートスケーリング設定)
      - [3.4.1 既存リソースの ID を追加取得](#341-既存リソースの-id-を追加取得)
      - [3.4.2 動的・静的しきい値アラートルールのデプロイ](#342-動的静的しきい値アラートルールのデプロイ)
      - [3.4.3 VMSS 標準オートスケーリングルールの設定（US8 用）](#343-vmss-標準オートスケーリングルールの設定us8-用)
      - [3.4.4 Phase 3 完了確認](#344-phase-3-完了確認)
    - [3.5 Phase 4: Chaos Studio ターゲット・実験登録](#35-phase-4-chaos-studio-ターゲット実験登録)
      - [3.5.1 Chaos Studio のデプロイ](#351-chaos-studio-のデプロイ)
      - [3.5.2 Phase 4 完了確認](#352-phase-4-完了確認)
    - [3.6 Phase 5: SRE Agent ポータル設定](#36-phase-5-sre-agent-ポータル設定)
      - [3.6.1 Teams コネクタの接続](#361-teams-コネクタの接続)
      - [3.6.2 Incident Platform の設定（US8 必須）](#362-incident-platform-の設定us8-必須)
        - [デフォルト Response Plan の追加と Severity 設定（インシデント起票に必須）](#デフォルト-response-plan-の追加と-severity-設定インシデント起票に必須)
      - [3.6.3 Log Analytics Workspace コネクタの設定（RCA 精度向上）](#363-log-analytics-workspace-コネクタの設定rca-精度向上)
      - [3.6.4 Knowledge Sources の設定（RCA 精度向上）](#364-knowledge-sources-の設定rca-精度向上)
        - [設計書ファイルのアップロード](#設計書ファイルのアップロード)
      - [3.6.5 カスタム指示の設定（日本語レポート）](#365-カスタム指示の設定日本語レポート)
      - [3.6.6 日次ヘルスチェックタスクの登録](#366-日次ヘルスチェックタスクの登録)
      - [3.6.7 動作確認（デモ前日）](#367-動作確認デモ前日)
    - [3.7 Phase 6: 学習データ蓄積](#37-phase-6-学習データ蓄積)
      - [3.7.1 最小蓄積期間](#371-最小蓄積期間)
      - [3.7.2 疑似トラフィックの生成](#372-疑似トラフィックの生成)
      - [3.7.3 定期自動化例（Windows タスクスケジューラ）](#373-定期自動化例windows-タスクスケジューラ)
    - [3.8 Phase 7: 予測オートスケーリングの有効化](#38-phase-7-予測オートスケーリングの有効化)
  - [4. デモ実施手順](#4-デモ実施手順)
    - [4.1 シナリオ US8【メインデモ】横断 E2E クローズドループ](#41-シナリオ-us8メインデモ横断-e2e-クローズドループ)
    - [4.2 シナリオ US1: 自動インシデント検知・対応](#42-シナリオ-us1-自動インシデント検知対応)
    - [4.3 シナリオ US2: パフォーマンス劣化 AI 診断](#43-シナリオ-us2-パフォーマンス劣化-ai-診断)
    - [4.4 シナリオ US3: DB フェイルオーバー監視](#44-シナリオ-us3-db-フェイルオーバー監視)
    - [4.5 シナリオ US5: 自然言語システム状態照会](#45-シナリオ-us5-自然言語システム状態照会)
    - [4.6 シナリオ US6: 動的しきい値アラート比較](#46-シナリオ-us6-動的しきい値アラート比較)
    - [4.7 シナリオ US7: 日次ヘルスチェック Teams 通知](#47-シナリオ-us7-日次ヘルスチェック-teams-通知)
    - [4.8 デモ後の環境復元](#48-デモ後の環境復元)
      - [ステップ 0: 現状確認](#ステップ-0-現状確認)
      - [ステップ 1: yes プロセスの停止（スパイク負荷の即時終了）](#ステップ-1-yes-プロセスの停止スパイク負荷の即時終了)
      - [ステップ 2: VMSS インスタンス数を 2 台に戻す](#ステップ-2-vmss-インスタンス数を-2-台に戻す)
      - [ステップ 3: 全 VM・VMSS の起動（deallocated の場合）](#ステップ-3-全-vmvmss-の起動deallocated-の場合)
      - [ステップ 4: Application Gateway の起動（Stopped の場合）](#ステップ-4-application-gateway-の起動stopped-の場合)
      - [ステップ 5: Spring Boot アプリの確認と再起動](#ステップ-5-spring-boot-アプリの確認と再起動)
      - [ステップ 6: 復元完了確認](#ステップ-6-復元完了確認)
      - [復元手順クイックリファレンス（コピペ用）](#復元手順クイックリファレンスコピペ用)
  - [5. 環境の削除](#5-環境の削除)
    - [5.1 SRE Agent RG の削除](#51-sre-agent-rg-の削除)
    - [5.2 rg-library-vmss-prod 内の AIOps 追加リソースの削除](#52-rg-library-vmss-prod-内の-aiops-追加リソースの削除)
      - [5.2.1 アラートルールの削除](#521-アラートルールの削除)
      - [5.2.2 VMSS オートスケーリング設定の削除](#522-vmss-オートスケーリング設定の削除)
      - [5.2.3 Chaos Studio ターゲット・実験の削除](#523-chaos-studio-ターゲット実験の削除)
      - [5.2.4 SRE Agent RBAC ロール割り当ての削除](#524-sre-agent-rbac-ロール割り当ての削除)
    - [5.3 削除完了確認](#53-削除完了確認)
  - [6. トラブルシューティング](#6-トラブルシューティング)
  - [7. 付録](#7-付録)
    - [7.1 新規作成リソース一覧](#71-新規作成リソース一覧)
    - [7.2 SRE Agent RBAC ロール割り当て一覧](#72-sre-agent-rbac-ロール割り当て一覧)
    - [7.3 デモシナリオ早見表](#73-デモシナリオ早見表)
    - [7.4 関連ドキュメント](#74-関連ドキュメント)

---

## 1. システム概要

本書は、AIOps / SRE Agent デモ環境（フィーチャー `002-aiops-sre-agent-demo`）を Microsoft Azure 上に構築・運用・削除するための手順書です。既存の図書館書籍検索システムを監視ターゲットとして、Azure SRE Agent による自律的インシデント対応・動的しきい値アラート・予測オートスケーリングをデモンストレーションします。

### 1.1 AIOps デモ環境の構成

| コンポーネント | リソース名 | RG / リージョン | 備考 |
|--------------|-----------|----------------|------|
| Azure SRE Agent | `sre-agent-library-vmss-prod` | `rg-sre-shared-prod` / `eastus2` | Japan East 非対応 |
| 動的しきい値アラート | `alert-api-response-dynamic-prod` / `alert-cpu-dynamic-prod` | `rg-library-vmss-prod` / Japan East | 監視対象: Application Insights・Backend VMSS |
| 静的しきい値アラート（比較用） | `alert-api-response-static-prod` / `alert-cpu-static-prod` | `rg-library-vmss-prod` / Japan East | US6 デモ用比較対象 |
| VMSS 標準オートスケール | `vmss-backend-prod` に追加設定 | `rg-library-vmss-prod` / Japan East | CPU > 70% / 5 分 / +1 インスタンス（US8 用） |
| VMSS 予測オートスケール | `vmss-backend-prod` に追加設定 | `rg-library-vmss-prod` / Japan East | `ForecastOnly` → `Enabled` 段階移行（US4 用） |
| Chaos Studio | 実験 5 本 | `rg-library-vmss-prod` / Japan East | Service-Direct / Agent-Based |
| SRE Agent RBAC | ロール割り当て 4 種 | `rg-library-vmss-prod` / Key Vault スコープ | クロス RG 監視のため |

### 1.2 デモ環境アーキテクチャ

```
┌─────────────────── rg-sre-shared-prod (eastus2) ─────────────────────┐
│  Azure SRE Agent                                                       │
│    - Managed Identity → クロス RG RBAC → rg-library-vmss-prod を監視        │
│    - Teams コネクタ（OAuth）: 日次ヘルスレポート自動投稿               │
│    - Scheduled Tasks: 毎日 23:00 UTC（= 翌 08:00 JST）自動実行         │
└───────────────────────────────────┬──────────────────────────────────┘
                    監視・制御（クロス RG RBAC）
                                    ↓
┌─────────────────── rg-library-vmss-prod (Japan East) ─────────────────────┐
│  Azure Monitor                                                         │
│    - 動的しきい値アラート × 3（レスポンスタイム / CPU / メモリ）               │
│    - 静的しきい値アラート × 3（比較用）                                 │
│    - Action Group: ag-library-vmss-prod → SRE Agent 通知                   │
│                                                                         │
│  vmss-backend-prod                                                      │
│    - 標準オートスケール（CPU > 70% / 5 分 / +1）← US8 クローズドループ │
│    - 予測オートスケール（ForecastOnly → Enabled）← US4 デモ            │
│                                                                         │
│  Chaos Studio                                                           │
│    - exp-backend-vm-stop        （Service-Direct: US1）               │
│    - exp-backend-cpu-pressure   （Agent-Based: US2 / US8）            │
│    - exp-backend-memory-pressure（Agent-Based: US5 / US8）            │
│    - exp-api-network-delay      （Agent-Based: US6）                  │
│    - exp-db-primary-stop        （Service-Direct: US3）               │
│                                                                         │
│  law-library-vmss-prod / appi-library-vmss-prod（既存・変更なし）                │
└─────────────────────────────────────────────────────────────────────┘
```

### 1.3 デプロイフロー概要

```
[Phase 1] SRE Agent + RBAC デプロイ（全 US の前提条件）
    ↓
[Phase 2] アラートルール + VMSS 標準オートスケール設定 → US8 MVP 確認可能
    ↓
[Phase 3] Chaos Studio ターゲット・実験登録 → US1 / US2 / US3 / US5 / US6 確認可能
    ↓
[Phase 4] SRE Agent ポータル設定（Teams コネクタ / Scheduled Task）→ US7 確認可能
    ↓
[Phase 5] PowerShell 疑似負荷スクリプトによる学習データ蓄積開始（3〜7 日以上継続）
    ↓
[Phase 6] 7 日後: 予測オートスケール Enabled 化 → US4 確認可能
```

---

## 2. 前提条件

### 2.1 必要なツール

| ツール | バージョン | 用途 |
|--------|-----------|------|
| Azure CLI | 2.60.0 以上 | インフラデプロイ・SRE Agent 管理 |
| Bicep CLI | 最新版 | `az bicep install` で自動インストール |
| PowerShell | 7.x 以上 | デプロイスクリプト・障害注入スクリプト・疑似負荷スクリプト（`Invoke-RestMethod` 使用） |

### 2.2 Azure 権限

| ロール | スコープ | 用途 |
|--------|---------|------|
| Contributor | サブスクリプション | SRE Agent RG 作成・リソース管理 |
| User Access Administrator | サブスクリプション | SRE Agent への RBAC 割り当て |
| Chaos Studio Contributor | `rg-library-vmss-prod` | Chaos Studio ターゲット登録 |

### 2.3 既存リソースの確認

```powershell
# 図書館システムが稼働していること
az group show --name rg-library-vmss-prod --query "properties.provisioningState" -o tsv
# → Succeeded

# 必要な既存リソースが存在すること
$rg = "rg-library-vmss-prod"
az monitor log-analytics workspace list --resource-group $rg --query "[].name" -o tsv
# → law-library-vmss-prod

az monitor app-insights component show --app appi-library-vmss-prod --resource-group $rg --query "appId" -o tsv
# → (Application Insights のアプリ ID が表示されること)

az monitor action-group list --resource-group $rg --query "[?name=='ag-library-vmss-prod'].name" -o tsv
# → ag-library-vmss-prod
```

### 2.4 リソースプロバイダーの確認

```powershell
$providers = @(
    'Microsoft.AlertsManagement',
    'Microsoft.Insights',
    'microsoft.chaos'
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

> **注意**: `Microsoft.SREAgent` は無効な名前空間です（Azure CLI で `InvalidResourceNamespace` エラーが発生します）。Azure SRE Agent の作成は **Azure Portal から手動** で行います（Section 3.3.3 参照）。

---

## 3. 構築手順

### 3.1 Azure サインインとリソースプロバイダー登録

```powershell
# サインイン確認
az login --tenant <YOUR_TENANT_ID>
az account set --subscription <YOUR_SUBSCRIPTION_ID>
az account show --query '{name:name, subscriptionId:id}' -o table
```

### 3.3 Phase 2: SRE Agent + RBAC デプロイ

> **対応タスク**: T002 → T003 → T004  
> **⚠️ CRITICAL**: この Phase が完了するまでアラート・Chaos Studio の動作確認は行わないこと

#### 3.3.1 SRE Agent 用 RG の作成

```powershell
# SRE Agent は Japan East 非対応のため米国リージョンを使用
$sreLocation = "eastus2"
$sreRg       = "rg-sre-shared-prod"

az group create --name $sreRg --location $sreLocation
```

#### 3.3.2 既存リソースの ID を取得

```powershell
$rg = "rg-library-vmss-prod"

$lawId  = az monitor log-analytics workspace show `
  --workspace-name law-library-vmss-prod `
  --resource-group $rg `
  --query "id" -o tsv

$appiId = az monitor app-insights component show `
  --app appi-library-vmss-prod `
  --resource-group $rg `
  --query "id" -o tsv

$kvName = az keyvault list --resource-group $rg --query "[0].name" -o tsv

Write-Host "LAW ID : $lawId"
Write-Host "APPI ID: $appiId"
Write-Host "KV Name: $kvName"
```

#### 3.3.3 SRE Agent の作成（Azure Portal 手動操作）

> **⚠️ 重要**: `Microsoft.SREAgent` は 2026-06-11 時点で ARM/Bicep デプロイ非対応です。  
> Bicep ファイル（`infra/modules/sre-agent.bicep`）はプレースホルダーのみです。  
> Azure SRE Agent は以下の手順で **Azure Portal から手動作成** してください。

1. Azure Portal（[https://portal.azure.com](https://portal.azure.com)）にサインイン
2. 上部検索バーで **「Azure SRE Agent」** または **「SRE Agent」** と検索
3. 検索結果から **Azure SRE Agent** を選択 → **作成（Create）** をクリック
4. 以下の内容を入力:

   | 項目 | 値 |
   |------|-----|
   | サブスクリプション | `<YOUR_SUBSCRIPTION_ID>` |
   | リソースグループ | `rg-sre-shared-prod` |
   | 名前 | `sre-agent-library-vmss-prod` |
   | リージョン | `East US 2`（Japan East は非対応） |

5. **ID（Identity）** タブ: **System assigned managed identity** を有効にする
6. **スコープ（Scope / Resources）** タブ: 監視対象として `rg-library-vmss-prod` を追加
7. **データコネクタ** タブ:
   - `law-library-vmss-prod`（Log Analytics Workspace）を追加
   - `appi-library-vmss-prod`（Application Insights）を追加
8. **Review + Create** → **Create** をクリック

> デプロイ完了後（約 2〜5 分）:

```powershell
# SRE Agent の System Assigned マネージドアイデンティティ プリンシパル ID を取得
# CLI で自動取得する場合（推奨）:
$srePrincipalId = az resource show `
  --resource-group rg-sre-shared-prod `
  --name sre-agent-library-vmss-prod `
  --resource-type "Microsoft.App/agents" `
  --query "identity.principalId" -o tsv
Write-Host "SRE Agent Principal ID: $srePrincipalId"
```

> **補足 — Portal での確認方法**: `rg-sre-shared-prod` → `sre-agent-library-vmss-prod` → 左メニュー **設定 > ID（マネージド ID）** → **システム割り当て済み** タブ → **オブジェクト（プリンシパル）ID** の値。  
> **注意**: `rg-sre-shared-prod` には User Assigned MSI（`sre-agent-library-vmss-prod-xxxxxxxx`）も表示されますが、RBAC に使うのは SRE Agent リソース本体の **System Assigned** の principalId です（User Assigned のオブジェクト ID とは異なります）。

#### 3.3.4 RBAC ロール割り当て（クロス RG）

```powershell
cd (git rev-parse --show-toplevel)
cd infra
az deployment group create `
  --resource-group $rg `
  --template-file modules/sre-agent-rbac.bicep `
  --parameters sreAgentPrincipalId=$srePrincipalId `
               keyVaultName=$kvName `
  --name "sre-agent-rbac-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
```

#### 3.3.5 Phase 2 完了確認

Azure Portal → `rg-sre-shared-prod` → SRE Agent リソース → **ポータルを開く** → 左サイドバーの「Resources」で `rg-library-vmss-prod` 内のリソースが表示されることを確認。

---

### 3.4 Phase 3: アラートルール + VMSS 標準オートスケーリング設定

> **対応タスク**: T005 → T006 → T008 → T009

#### 3.4.1 既存リソースの ID を追加取得

```powershell
$backendVmssId = az vmss show `
  --resource-group $rg `
  --name vmss-backend-prod `
  --query "id" -o tsv

$agId = az monitor action-group show `
  --resource-group $rg `
  --name ag-library-vmss-prod `
  --query "id" -o tsv

$lawId = az monitor log-analytics workspace show `
  --resource-group $rg `
  --workspace-name law-library-vmss-prod `
  --query "id" -o tsv

Write-Host "Backend VMSS ID: $backendVmssId"
Write-Host "Action Group ID: $agId"
Write-Host "LAW ID          : $lawId"
```

#### 3.4.2 動的・静的しきい値アラートルールのデプロイ

```powershell
cd (git rev-parse --show-toplevel)
cd infra
az deployment group create `
  --resource-group $rg `
  --template-file modules/aiops-alert-rules.bicep `
  --parameters env=prod `
               appInsightsId=$appiId `
               backendVmssId=$backendVmssId `
               actionGroupId=$agId `
               staticResponseTimeThresholdMs=3000 `
               staticCpuThresholdPercent=80 `
               staticMemoryAvailablePercentThreshold=25 `
  --name "aiops-alert-rules-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
```

#### 3.4.3 VMSS 標準オートスケーリングルールの設定（US8 用）

```powershell
# 既存のオートスケール設定名を取得（または新規作成）
$autoscaleName = "autoscale-backend-prod"

az monitor autoscale create `
  --resource-group $rg `
  --resource vmss-backend-prod `
  --resource-type Microsoft.Compute/virtualMachineScaleSets `
  --name $autoscaleName `
  --min-count 2 --max-count 6 --count 2

# スケールアウトルール: CPU > 70% を 5 分持続 → +1 インスタンス
az monitor autoscale rule create `
  --resource-group $rg `
  --autoscale-name $autoscaleName `
  --scale out 1 `
  --condition "Percentage CPU > 70 avg 5m"

# スケールインルール: CPU < 30% を 10 分持続 → -1 インスタンス
az monitor autoscale rule create `
  --resource-group $rg `
  --autoscale-name $autoscaleName `
  --scale in 1 `
  --condition "Percentage CPU < 30 avg 10m"
```

#### 3.4.4 Phase 3 完了確認

```powershell
# アラートルール 4 本が存在することを確認
az monitor metrics alert list --resource-group $rg --query "[].name" -o table

# オートスケール設定が存在することを確認
az monitor autoscale list --resource-group $rg --query "[].name" -o table
```

> **この時点で US8 MVP デモが実施可能です。**

---

### 3.5 Phase 4: Chaos Studio ターゲット・実験登録

> **対応タスク**: T010 → T012  
> **⚠️ 注意**: 障害注入スコープは `rg-library-vmss-prod` に限定すること（他 RG への適用禁止）

#### 3.5.1 Chaos Studio のデプロイ

> **処理の概要**: Bicep デプロイ時に `id-chaos-agent-prod`（user-assigned managed identity）を自動作成します。  
> デプロイ後に `az vmss identity assign` で Backend VMSS に割り当てる必要があります。

```powershell
# ① 現在の VMSS インスタンス ID を確認（インスタンス ID は再デプロイ・リイメージで増加する）
#    backendVmssInstanceIds に実際の ID を渡すこと（デフォルト [0,1] は初回デプロイのみ有効）
$instIds = az vmss list-instances `
  --resource-group $rg --name vmss-backend-prod `
  --query "[].instanceId" -o tsv
# カンマ区切りに変換して JSON 配列文字列を作成
$instIdsJson = "[" + ($instIds -split "\s+" | Where-Object {$_} | ForEach-Object { $_ } | Join-String -Separator ",") + "]"
Write-Host "VMSS Instance IDs: $instIdsJson"

# ② Chaos Studio デプロイ（id-chaos-agent-prod を自動作成）
cd (git rev-parse --show-toplevel)
cd infra
$chaosDeployOutput = az deployment group create `
  --resource-group $rg `
  --template-file modules/chaos-studio.bicep `
  --parameters location=japaneast `
               env=prod `
               backendVmssName=vmss-backend-prod `
               dbPrimaryVmName=vm-db-primary-prod `
               enableAgentBasedFaults=true `
               backendVmssInstanceIds=$instIdsJson `
  --name "chaos-studio-$(Get-Date -Format 'yyyyMMdd-HHmmss')" `
  --query "properties.outputs" -o json | ConvertFrom-Json
Write-Host "Chaos Agent Identity Resource ID: $($chaosDeployOutput.chaosAgentIdentityResourceId.value)"

# ③ デプロイで作成された id-chaos-agent-prod を Backend VMSS に割り当てる
#    （ChaosLinuxAgent が IMDS でトークン取得するために必須）
$chaosIdentityId = $chaosDeployOutput.chaosAgentIdentityResourceId.value
az vmss identity assign `
  --resource-group $rg `
  --name vmss-backend-prod `
  --identities $chaosIdentityId
Write-Host "Chaos Agent MSI を Backend VMSS に割り当て完了"
```

> **`backendVmssInstanceIds` について**: Chaos Studio の Agent-Based 実験では、ターゲットとする VMSS インスタンス ID を明示する必要があります。  
> VMSS インスタンス ID はリイメージ・再デプロイのたびに増加するため（例: 初回は 0,1 → 再デプロイ後は 24,25）、  
> デプロイ前に必ず `az vmss list-instances` で現在の ID を確認してください。  
> 存在しない ID を指定すると実験実行時に `Unable to find healthy agents` エラーになります。

> `enableAgentBasedFaults=true` にすると CPU pressure・Network Delay 実験（US2・US6 用）が有効になります。  
> 最初は `false` でデプロイして US1・US3 のみ確認し、後から `true` で再デプロイすることも可能です。

#### 3.5.2 Phase 4 完了確認

Azure Portal → `rg-library-vmss-prod` → Chaos Studio で以下の実験が登録されていることを確認:

| 実験名 | タイプ | 対象 | 用途 |
|--------|--------|------|------|
| `exp-backend-vm-stop-prod` | Service-Direct | `vmss-backend-prod` インスタンス | US1 |
| `exp-backend-cpu-pressure-prod` | Agent-Based | `vmss-backend-prod` インスタンス | US2 |
| `exp-api-network-delay-prod` | Agent-Based | `vmss-backend-prod` インスタンス | US6 |
| `exp-db-primary-stop-prod` | Service-Direct | `vm-db-primary-prod` | US3 |

---

### 3.6 Phase 5: SRE Agent ポータル設定

> **対応タスク**: T020 → T021 → T022  
> **注意**: SRE Agent ポータルは英語インターフェースのみです

#### 3.6.1 Teams コネクタの接続

Custom Agent の作成時に Teams 通知ツールを割り当てられるよう、最初に Teams コネクタを作成します。

**ステップ 1: コネクタの選択**

1. SRE Agent ポータル → 左サイドバー → **ビルダー** → **Connectors** をクリック
2. **「+ コネクタ」** → コネクタ一覧から **「Microsoft Teams」** を選択 → **「次へ」**

**ステップ 2: コネクタの設定**

3. 担当チームアカウント（Teams チャンネルへの投稿権限を持つアカウント）で OAuth サインイン → **「次へ」**

**ステップ 3: Configure tools**

4. ツール一覧をスクロールし、以下の2つだけにチェックを入れる:

  | ツール名 | チェック | アクセス許可 | 用途 |
  |---------|---------|------------|------|
  | **Post message in a chat or channel** | ✅ | **Allow** | 新規スレッドへの初回通知（必須） |
  | **Reply with a message in a channel** | ✅ | **Allow** | 同一インシデントの既存スレッドへの更新（推奨） |
  | その他すべて | ❌ | — | 本手順には不要 |

  > **Allow / Ask の違い**: `Allow` = 人の承認なしに自律実行。`Ask` = 実行前に承認が必要。
  > 通知処理自体で承認待ちが発生しないよう、上記のツールはすべて **Allow** に設定してください。

> **ツール選択のポイント**:
> - 添付画面の **Reply with a message in a channel** だけでは、返信先となる親メッセージがない初回通知を送信できません。**Post message in a chat or channel** も必ず有効にしてください。
> - **Reply with an adaptive card in a channel** は、今回のテキスト通知には不要です。
> - **Conversation location for where to post** と **Get unified action input metadata** は動的入力を構成するための内部補助操作であり、エージェントへ公開する通知ツールとしては選択しません。

5. **「次へ」** をクリック

**ステップ 4: Review & Create**

6. 設定内容を確認して **「作成」** をクリック
7. Connectors 一覧に Microsoft Teams が「接続済み」（✅）で表示されることを確認

#### 3.6.2 Incident Platform の設定（US8 必須）

> **⚠️ この手順を省略すると SRE Agent がインシデントを自動起票しません。** US8 デモの前提条件です。

1. SRE Agent ポータル → 左サイドバー → **ビルダー** → **Incident Platform** をクリック
2. **「Incident Platform」** ドロップダウンから **「Azure Monitor」** を選択
3. 表示される設定項目を入力して **「保存」** をクリック
4. インシデント タブに戻り、ステータスが「接続済み」になっていることを確認

> **選択肢**: PagerDuty / ServiceNow / **Azure Monitor**（デモ環境では Azure Monitor を選択）  
> **効果**: Azure Monitor アラート（`alert-cpu-dynamic-prod` 等）が発報されると、SRE Agent が自動でインシデントを起票し、RCA と推奨アクションを提示します。

##### デフォルト Response Plan の追加と Severity 設定（インシデント起票に必須）

> **⚠️ Incident Platform を接続しただけではインシデントは起票されません。** Response Plan を手動で追加し、Severity を「Sev0〜Sev3」に設定する必要があります。

この Response Plan から入力待ち通知を送信するため、先にインシデント対応用 Custom Agent を作成し、その Custom Agent のノードから Incident Trigger を作成します。

> **重要**: **Incident Response Plans** 一覧から作成した既存 Plan の編集画面では、Custom Agent を後から選択・変更できません。Custom Agent との関連付けは、**Agent Canvas 上の Custom Agent ノードから Incident Trigger を作成した時点で暗黙に設定**されます。

**ステップ 1: インシデント対応用 Custom Agent の作成**

5. 左サイドバー → **ビルダー** → **Agent Canvas** を開く
6. **Create** → **Custom Agent** をクリックする
7. 以下の基本情報を入力する:

    | 項目 | 設定値 |
    |------|-------|
    | Name | `incident-responder-library-prod` |
    | Handoff Description | `rg-library-vmss-prod の Azure Monitor インシデントを調査し、対応案の提示と入力待ち通知を行う` |

  8. Teams で投稿先チャネルを開き、**「チャネルへのリンクを取得」**からチャネルURLをコピーする
  9. **Instructions** に以下を貼り付け、`<...>` の2箇所を実際の投稿先に置き換える:

    ```text
    ## 役割
    Azure Monitor から受信した rg-library-vmss-prod のインシデントを調査し、根本原因、影響範囲、推奨アクションを日本語で報告する。

    ## Teams 投稿先
    - チャネル名: <投稿先のチーム名 / チャネル名>
    - チャネルURL: <「チャネルへのリンクを取得」で取得したURL>
    - すべての入力待ち通知は、上記チャネルURLで一意に指定されたチャネルへ投稿する。
    - チャネルURLが未設定、プレースホルダーのまま、またはアクセス不能な場合は、類似名のチャネルや別チャネルを推測して使用しない。設定エラーをインシデントスレッドへ記録し、処理を停止する。

    ## ユーザー入力待ち時の Teams 通知
    - 調査を継続するためにユーザーの入力、選択、権限付与、または Azure 操作の承認が必要になった場合は、ユーザーへの質問または承認要求を表示してターンを終了する前に、Microsoft Teams の Post message ツールを必ず 1 回実行し、上記の Teams 投稿先へ送信する。
    - Teams メッセージの件名は「[要対応] SRE Agent がユーザー入力を待っています」とする。
    - Teams メッセージには、取得可能な範囲でインシデント ID、タイトル、Severity、影響リソース、判明した原因、ユーザーに求める入力または承認内容、提案操作と想定影響を含める。
    - Teams 投稿は通知のみを目的とする。承認が必要な Azure 操作は、SRE Agent ポータルで承認されるまで実行しない。
    - 同一インシデントかつ同一の確認事項は重複投稿しない。内容に重要な更新がある場合は Reply with a message in a channel ツールで既存スレッドを更新する。
    - Teams 投稿に失敗した場合は失敗理由をインシデントスレッドに記録し、承認を得ずに処理を続行しない。
    ```

> **投稿先の整合性**: `チャネルURL`には、Section 3.6.1でTeamsコネクタへ設定したチャネルと同じチャネルのURLを指定してください。

10. **Choose tools**（または **Advanced settings** → **Tools** → **Choose tools**）を開く
11. Microsoft Teams コネクタから以下を選択する:
  - **Post message in a chat or channel**: 必須（初回通知）
  - **Reply with a message in a channel**: 推奨（同一インシデントの更新）
12. **Save** をクリックして Custom Agent を保存する
13. **Agent Canvas** → **Test playground** で `incident-responder-library-prod` を選択し、以下を送信する:

  ```text
  [TEST] 実際の Azure 操作は行わず、vmss-backend-prod の再起動についてユーザー承認が必要になったと仮定し、Instructions の「Teams 投稿先」で指定したチャネルに入力待ち通知を投稿してください。
  ```

14. 指定した Teams チャネルに `[要対応] SRE Agent がユーザー入力を待っています` というテスト通知と `View thread` リンクが表示されることを確認する

**ステップ 2: Custom Agent ノードから Response Plan を作成**

15. 既に **Incident Response Plans** 一覧から `Default` を作成している場合は、対象 Plan を **Turn off** にしてから削除する
16. 左サイドバー → **ビルダー** → **Agent Canvas** を開き、**Canvas view** に切り替える
17. `incident-responder-library-prod` ノードの**左側にある丸い + ボタン**をクリックする
18. **Add incident trigger**（または **Trigger** → **Incident response plan**）を選択する
19. 以下の設定でウィザードを進める:

   | 項目 | 設定値 |
   |------|-------|
   | Incident response plan name | `Default`（任意） |
   | Severity | **Sev0〜Sev3**（致命的〜中程度の障害をカバー） |
   | Title contains | 空欄（すべての該当アラートを対象） |
   | Agent autonomy level | **Review**（Azure 変更操作はユーザー承認待ちにする） |
   | Alert reinvestigation cooldown | **Enable / 3 hours**（既定値） |

20. **Save response plan** 画面で **Save** をクリックする
21. Agent Canvas 上で `Default` の Trigger ノードが `incident-responder-library-prod` ノードへ線で接続されていることを確認する
22. **Table view** → **Incident response plans** タブを開き、`Default` の Custom agent name が `incident-responder-library-prod`、Autonomy が `Review` であることを確認する
23. インシデント画面に戻り、次の CPU スパイク発生時にインシデントが起票されることを確認する

> **Save response plan 画面について**: Custom Agent の選択欄は表示されず、Autonomy と cooldown だけが表示されます。手順 17〜18 のように Custom Agent ノードから作成していれば、その Agent は既に関連付け済みです。

> **重複実行の防止**: システム作成の `quickstart_handler` など、同じ Severity を処理する Response Plan が既に有効な場合は無効化または削除してください。複数の Plan が同じアラートに一致すると、調査や通知が重複する場合があります。

> **ポイント**: Severity が特定の値（例: Sev1 のみ）に絞られていると、その範囲外のアラートからはインシデントが起票されません。このデモでは Sev0〜Sev3 のアラート（静的しきい値アラート等）をインシデント起票の対象とします。なお、動的しきい値アラートは Sev4 のため、この Response Plan ではインシデント起票されません（情報通知・監視目的）。

#### 3.6.3 Log Analytics Workspace コネクタの設定（RCA 精度向上）

> **効果**: Log Analytics ワークスペースを接続することで、SRE Agent がメトリクス・ログを参照し、CPU スパイクの根本原因を「スレッド枯渇」「DB 接続タイムアウト」層までドリルダウンできます。  
> **注意**: 保存時に SRE Agent の Managed Identity に `Log Analytics Reader` ロールが `rg-library-vmss-prod` スコープで自動付与されます。

**ステップ 1: Configure logging provider を開く**

1. SRE Agent ポータル → 左サイドバー → **ビルダー** → **Connectors** をクリック
2. **「Log Analytics」** の行の `+` ボタンをクリック → **「Configure logging provider」** ウィザードが開く

**ステップ 2: Choose a logging provider**

3. プロバイダー一覧から **「Azure Log Analytics」** を選択して **「次へ」** をクリック

**ステップ 3: Set up logging provider**

4. 以下の内容を入力:

   | 項目 | 設定値 |
   |------|-------|
   | 名前 | `connector-log-law`（任意） |
   | サブスクリプション | `MCAPS-Hybrid-REQ-145158-2026-tkameda` |
   | リソース グループ | `rg-library-vmss-prod` |
   | Log Analytics workspace | `law-library-vmss-prod` |

5. ワークスペース選択後、入力欄の下に **`law-library-vmss-prod`（`rg-library-vmss-prod · b7cf3ade`）** が緑色チェックで表示されることを確認
6. **「次へ」** をクリック

**ステップ 4: 確認と追加**

7. 内容を確認して **「追加」**（または **「保存」**）をクリック
8. Connectors 一覧に `law-connector` が接続済み（✅）で表示されることを確認

#### 3.6.4 Knowledge Sources の設定（RCA 精度向上）

> **効果**: システムの正常動作・設計意図・API 仕様を SRE Agent が把握することで、RCA の精度と推奨アクションの適切さが向上します。

##### 設計書ファイルのアップロード

1. SRE Agent ポータル → 左サイドバー → **ビルダー** → **Knowledge Sources** をクリック
2. **「ドキュメント」** の行の `+` ボタンをクリック
3. 以下のファイルを **1 ファイルずつ** アップロードする:

   | ファイル | 内容 |
   |---------|------|
   | `specs/001-library-book-search/spec.md` | 機能要件・受け入れ条件 |
   | `specs/001-library-book-search/data-model.md` | DB エンティティ・制約・データ量 |
   | `specs/001-library-book-search/plan.md` | アーキテクチャ構成・既知問題 |
   | `specs/001-library-book-search/contracts/api.md` | REST API 仕様・通信フロー図 |
   | `docs/adr/ADR.md` | アーキテクチャ決定記録（全 ADR） |
   | `specs/001-library-book-search/research.md` | 技術選定根拠・インフラ構成詳細 |

7. 全ファイルのアップロード完了後、ドキュメント行に登録件数が表示されることを確認

> **注意**: `aiops-deploy-guide.md`・`specs/002-aiops-sre-agent-demo/` 配下のファイルは**アップロード禁止**です。ストレステスト・Chaos Studio・デモ手順が含まれており、SRE Agent がデモシナリオを認識してしまいます。

#### 3.6.5 カスタム指示の設定（日本語レポート）

> **効果**: SRE Agent の分析・報告・推奨アクションがすべて日本語で出力されます。デモ観客への説明が容易になり、インシデント対応の流れが直感的に伝わります。

1. SRE Agent ポータル → 左サイドバー → **ビルダー** → **Capabilities（機能）** をクリック
2. **「Custom Instructions（カスタム指示）」** 欄を開く
3. 以下のテキストを貼り付ける:

   ````
   ## 言語
   - すべての分析・報告・推奨アクション・ユーザーへの質問は **日本語** で記述すること。
   - 技術用語（リソース名、Azure サービス名、コマンド例）は英語のまま維持してよい。

   ## 分析・報告のスタイル
   - 報告は必ず以下の構造で整理すること:
     1. **サマリー**: 発生事象と影響範囲を 2〜3 文で要約
     2. **根本原因 (RCA)**: 観測データに基づく原因の特定（推測の場合はその旨を明記）
     3. **影響コンポーネント**: 対象リソース名・インスタンス ID を列挙
     4. **推奨アクション**: 優先度順に箇条書きで提示
     5. **次のステップ**: ユーザーに確認・承認を求める場合は明示

   ## 動作規則
   - ユーザーに質問する場合は、質問を提示した後に必ずターンを終了し、ユーザーの応答を待つこと。同じ質問を繰り返さないこと。
   - 自律的にアクションを実行する前に、影響範囲と実行内容を日本語で説明し、確認を求めること。
   - メトリクスやログが取得できない場合は、その旨を明記したうえで取得できた情報のみで報告を続行すること。
   ````

4. **「保存」** をクリック
5. チャット欄で `現在の環境の状態を教えてください` と入力し、応答が日本語で返ることを確認

#### 3.6.6 日次ヘルスチェックタスクの登録

> **事前準備**: 投稿先チャンネルの直接リンクを取得しておく。  
> Teams → 投稿先チャンネル → 右上「‥‥」→ **「チャンネルへのリンクを取得」** でコピー。  
> リンク例: `https://teams.microsoft.com/l/channel/<channelId>/...?groupId=<teamId>`  
> チーム名・チャンネル名での指定では同名チームが複数存在する場合に誤投稿のリスクがあるため、**チャンネルリンクを使うことで一意に特定**できます。

1. 左サイドバー → **Scheduled Tasks** → **New task** をクリック
2. 以下の内容を入力:

| 項目 | 値 |
|------|-----|
| Task name | `daily-health-check-library-prod` |
| Schedule | Daily / 23:00 UTC（= 翌 08:00 JST） |
| Execution mode | Review mode（確認後に Autonomous mode へ切り替え可） |

3. Task instructions（自然言語）に以下を入力:

```
# rg-library-vmss-prod 環境ヘルスチェックエージェント

## ゴール
リソースグループ `rg-library-vmss-prod` 内の全コンポーネントの稼働状態を包括的に診断し、異常を検出・報告する。

## 対象コンポーネント
- フロントエンド VMSS
- バックエンド VMSS
- DB VM プライマリ
- DB VM スタンバイ

## 実行タスク
1. **稼働状態確認**: 各コンポーネントの現在のプロビジョニング状態・電源状態を取得する。
2. **再起動検出**: 過去 24 時間以内に再起動が発生したコンポーネントを特定し、再起動時刻と原因（取得可能な場合）を報告する。
3. **CPU 使用率チェック**: CPU 使用率が 80% を超えているコンポーネントを報告する。
4. **エラー率チェック**: エラー率が 1% を超えているサービスを報告する。
5. **前日比較**: 現在のエラー率を前日（過去 24 時間）の平均値と比較し、増減傾向を示す。
6. **Teams 投稿**: 結果をまとめて以下のチャンネルリンク先に投稿する。
   投稿先チャンネル: <ここに「チャンネルへのリンクを取得」で取得したURLを貼り付ける>

   > ⚠️ 保存前に上記 URL を実際のチャンネルリンクに置き換えること。

## 出力フォーマット
結果は以下の構造で整理すること:
- **サマリー**: 全体の健全性（正常 / 要注意 / 異常）
- **コンポーネント別ステータス**: 各コンポーネントの状態を表形式で表示
- **アラート項目**: 閾値超過・再起動などの異常を箇条書きで明示
- **エラー率比較**: 現在値 vs 前日平均（増減率を含む）

## エッジケース処理
- メトリクスが取得できないコンポーネントがある場合、その旨を明記し、取得可能な情報のみで報告を続行する。
- コンポーネントが存在しない、またはリソースグループにアクセスできない場合は、エラー内容を明確に報告する。
- Teams 投稿に失敗した場合は、投稿内容をそのまま会話内に出力し、ユーザーに手動投稿を依頼する。

## 言語
すべての出力・報告・Teams 投稿・ユーザーへの質問は **日本語** で行うこと。

## 重要な動作規則
ユーザーに質問する場合は、質問を提示した後に必ずターンを終了し、ユーザーの応答を待つこと。同じ質問を繰り返さないこと。
```

4. 「Save」をクリックして保存
5. タスク一覧で **Next execution** が翌 23:00 UTC であることを確認

#### 3.6.7 動作確認（デモ前日）

Scheduled Task を **手動で即時実行** し、Teams チャンネルに以下が含まれるメッセージが投稿されることを確認:

- 全コンポーネントの稼働状態（例: ✅ frontend VMSS: 2/2 instances healthy）
- 直近 24 時間のアラート発報件数
- CPU 使用率・エラー率の前日比較
- 推奨フォローアップアクション（異常がある場合のみ）
- フッター: "Sent by Azure SRE Agent"

---

### 3.7 Phase 6: 学習データ蓄積

動的しきい値アラートと予測オートスケーリングは学習データが必要です。デモ予定日から逆算して早期に開始してください。

#### 3.7.1 最小蓄積期間

| 機能 | 最小期間 | 推奨期間 | 用途 |
|------|---------|---------|------|
| 動的しきい値アラート（基本） | 3 日 / 30 サンプル | 3 週間（週次パターン検出） | US6 |
| 予測オートスケーリング | 7 日 | 15 日（最大精度） | US4 |

#### 3.7.2 疑似トラフィックの生成

```powershell
# ローカル端末の PowerShell 7 から直接実行（VM への SSH・WSL は不要）
$baseUrl     = "https://<AGW-パブリックIP>"
$loginResp   = Invoke-RestMethod -Uri "$baseUrl/api/auth/login" -Method Post `
    -ContentType "application/json" `
    -Body '{"username":"user01","password":"Password@123"}' `
    -SkipCertificateCheck
$token       = $loginResp.token
Write-Host "JWT 取得成功"

$targetUrl   = "$baseUrl/api/books/search?q=%E3%81%AE"  # q=の (約25冊マッチ、N+1 DBクエリで負荷発生)
$durationMin = 120   # 実行時間（分）
$rps         = 10    # 平常時の学習データ蓄積用
$endTime     = (Get-Date).AddMinutes($durationMin)

Write-Host "ウォームアップ開始: $rps RPS / $durationMin 分間 → $(Get-Date $endTime -Format 'HH:mm:ss') まで継続"
while ((Get-Date) -lt $endTime) {
    1..$rps | ForEach-Object -Parallel {
        try {
            Invoke-RestMethod -Uri $using:targetUrl -Method Get `
                -Headers @{ Authorization = "Bearer $using:token" } `
                -SkipCertificateCheck -TimeoutSec 5 | Out-Null
        } catch {}
    } -ThrottleLimit $rps
}
Write-Host "ウォームアップ完了"
```

> **注意**: US8 デモ当日のスパイク負荷注入（Section 4.1）とは別のスクリプトです。
> 学習中にスパイク負荷を誤って実行すると、学習データが汚染される場合があります。

#### 3.7.3 定期自動化例（Windows タスクスケジューラ）

```powershell
# Windows タスクスケジューラで 2 時間ごとに 30 分間のウォームアップを自動実行
# ※ 管理者権限の PowerShell で実行すること
$scriptBody = @'
$baseUrl   = "https://<AGW-パブリックIP>"
$loginResp = Invoke-RestMethod -Uri "$baseUrl/api/auth/login" -Method Post `
    -ContentType "application/json" `
    -Body '{"username":"user01","password":"Password@123"}' `
    -SkipCertificateCheck
$token     = $loginResp.token
$targetUrl = "$baseUrl/api/books/search?q=%E3%81%AE"  # q=の (約25冊マッチ、N+1 DBクエリで負荷発生)
$endTime   = (Get-Date).AddMinutes(30)
while ((Get-Date) -lt $endTime) {
    1..10 | ForEach-Object -Parallel {
        try {
            Invoke-RestMethod -Uri $using:targetUrl -Method Get `
                -Headers @{ Authorization = "Bearer $using:token" } `
                -SkipCertificateCheck -TimeoutSec 5 | Out-Null
        } catch {}
    } -ThrottleLimit 10
}
'@
$scriptPath = "$env:USERPROFILE\scripts\demo-warmup-load.ps1"
New-Item -ItemType Directory -Force (Split-Path $scriptPath) | Out-Null
Set-Content -Path $scriptPath -Value $scriptBody

$action  = New-ScheduledTaskAction -Execute 'pwsh' `
             -Argument "-NonInteractive -File `"$scriptPath`""
$trigger = New-ScheduledTaskTrigger -RepetitionInterval (New-TimeSpan -Hours 2) `
             -Once -At (Get-Date).Date
Register-ScheduledTask -TaskName "demo-warmup-load" `
  -Action $action -Trigger $trigger -RunLevel Highest -Force
Write-Host "タスクスケジューラへの登録完了（2 時間ごとに自動実行）"
```

---

### 3.8 Phase 7: 予測オートスケーリングの有効化

> **実施タイミング**: Phase 6 開始から 7 日以上経過後  
> **対応タスク**: T030

```powershell
cd (git rev-parse --show-toplevel)
cd infra
az deployment group create `
  --resource-group rg-library-vmss-prod `
  --template-file modules/predictive-autoscale.bicep `
  --parameters backendVmssName=vmss-backend-prod `
               location=japaneast `
               env=prod `
               scaleMode=Enabled `
               minInstances=2 `
               maxInstances=4 `
  --name "predictive-autoscale-enabled-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
```

**確認**: Azure Portal → `vmss-backend-prod` → **スケーリング** → 予測スケーリングのグラフが表示されること。

---

## 4. デモ実施手順

### 4.1 シナリオ US8【メインデモ】横断 E2E クローズドループ

> **このシナリオが AIOps デモのクライマックスです。** 高負荷発生から約 10 分で AI が検知・診断・対応・解消まで自動完結します。

**事前確認チェックリスト（デモ開始前）**:

- [ ] Backend VMSS の現在インスタンス数を確認（例: 2 台）
- [ ] Azure Portal → `vmss-backend-prod` → スケーリング → 標準ルールが「有効」になっていること
- [ ] SRE Agent ダッシュボードを開いておく（**Incidents** タブ）
- [ ] Azure Monitor → **アラート** ページを別タブで開いておく
- [ ] スパイク負荷用 PowerShell ターミナルを用意しておく

**ステップ 1: CPU + メモリ高負荷注入**

> **実行場所**: ローカル端末（Windows PowerShell）  
> **方式**: `az vmss run-command` + `stress-ng` を全インスタンスに投入（`nohup/disown` でシェル終了後も継続）  
> - CPU 95% × 10 分（600 秒）  
> - 物理メモリ 90% × 15 分（900 秒）  
> CPU アラートは約 5〜6 分後、メモリアラートは約 15〜20 分後に発報します。

```powershell
.\scripts\demo-inject-fault.ps1 -Scenario us8-combined-pressure
```

> 観客へ: *「バックエンド VMSS 全インスタンスに CPU と物理メモリへの高負荷を同時に注入しています」*

**デモ緊急停止時（stress-ng を即時終了）**:

```powershell
$rg   = "rg-library-vmss-prod"
$vmss = "vmss-backend-prod"
$ids  = (az vmss list-instances -g $rg -n $vmss --query "[].instanceId" -o tsv) -split "`n" |
        Where-Object { $_ -match '^\d+$' }
foreach ($id in $ids) {
    az vmss run-command invoke -g $rg -n $vmss `
        --instance-id $id --command-id RunShellScript `
        --scripts "pkill stress-ng; echo cleanup_ok" `
        --query "value[0].message" -o tsv 2>&1
}
```

**ステップ 2: CPU・メモリ上昇を観察（〜2〜5 分後）**

Azure Portal → `vmss-backend-prod` → **メトリクス** で `Percentage CPU` の急上昇を確認。  
並行して同じ **メトリクス** で `Available Memory Percentage` の急下降も確認。

> 観客へ: *「CPU 使用率が 70% を超え、使用可能メモリも下降しています。Azure Monitor が両方のアラートを発報します」*

**ステップ 3: SRE Agent インシデント確認（〜3〜5 分後）**

SRE Agent ダッシュボード → **Incidents** で新規インシデントが自動起票されていることを確認。

確認ポイント:
- インシデントタイトル（例: "Backend VMSS resource pressure detected"）
- RCA サマリー: CPU 高負荷 + メモリ不足の複合要因として分析されていること
- 発報アラート: `alert-cpu-dynamic-prod` および `alert-memory-dynamic-prod`
- 推奨アクション: スケールアウトとメモリリーク調査

> 観客へ: *「SRE Agent が CPU とメモリの複合障害として自動診断しました」*

**ステップ 4: VMSS スケールアウト確認（〜5〜7 分後）**

Azure Portal → `vmss-backend-prod` → **インスタンス** で台数が 2 → 3 台（または 4 台）に増加していることを確認。

> **注意**: スケールアウトは CPU トリガー（標準オートスケール CPU > 70%）によって発動します。  
> 観客へ: *「CPU 指標に基づくオートスケーリングが発動し、新しいインスタンスが自動追加されました」*

**ステップ 5: CPU・メモリ正常化を観察（〜10〜15 分後）**

- CPU 圧力終了（10 分）→ 新規インスタンスへ負荷分散 → CPU 使用率が正常範囲（30〜40%）に復帰
- メモリ圧力終了（15 分）→ 物理メモリ解放 → Available Memory Percentage が正常値に復帰

**ステップ 6: SRE Agent インシデント解消確認（〜14〜16 分後）**

SRE Agent ダッシュボード → **Incidents** でインシデントが **Mitigated / Resolved** に遷移していることを確認。

| タイムライン項目 | 期待内容 | 目安 |
|----------------|---------|-----|
| Alert Detected (CPU) | CPU 動的しきい値超過検知 | 〜5〜6 分 |
| Alert Detected (メモリ) | Available Memory Percentage 低下検知 | 〜5〜7 分 |
| Incident Created | CPU+メモリ複合 RCA と推奨アクション | 〜5〜7 分 |
| Scale-out Triggered | VMSS インスタンス追加（CPU トリガー） | 〜5〜7 分 |
| Recovery Detected (CPU) | CPU 正常化を検知 | 〜10〜12 分 |
| Recovery Detected (メモリ) | メモリ正常化を検知 | 〜15〜18 分 |
| Incident Mitigated | 複合障害の自動対応完了 | 〜15〜16 分 |

> 観客へ: *「高負荷発生から約 15 分で、AI が CPU・メモリの複合障害を検知・診断・対応・解消まで自動完結しました」*

---

### 4.2 シナリオ US1: 自動インシデント検知・対応

**期待結果**: バックエンド VM 停止後 5 分以内に SRE Agent がインシデント起票・RCA 表示・推奨ランブック提示

```powershell
# 事前確認: SRE Agent ダッシュボード → Incidents タブを開いておく
# バックエンド VM 1 台を停止して障害を注入
.\scripts\demo-inject-fault.ps1 -Scenario us1-backend-stop
```

確認ポイント:

1. SRE Agent インシデント自動起票（5 分以内）
2. RCA サマリーに「VM instance stopped」が記録されていること
3. 推奨ランブック（VMSS インスタンス修復手順）が提示されること
4. 承認後の自動修復実行（インスタンス再起動・ヘルス確認）

---

### 4.3 シナリオ US2: パフォーマンス劣化 AI 診断

**期待結果**: CPU 高負荷注入後、Application Insights でパフォーマンスアラートが発報し SRE Agent がボトルネックを特定

```powershell
.\scripts\demo-inject-fault.ps1 -Scenario us2-cpu-pressure
```

確認ポイント:

1. Application Insights → **調査** → **パフォーマンス** でレスポンスタイム上昇を確認
2. SRE Agent が劣化原因（CPU リソース枯渇 / スレッドプール枯渇 等）を特定していること
3. 推奨対応策（スケールアウト or リソース増強）が提示されること

---

### 4.4 シナリオ US3: DB フェイルオーバー監視

**期待結果**: DB プライマリ VM 停止後、pg_auto_failover によるスタンバイへの切り替えが完了しても書籍検索 API が継続稼働

```powershell
# 事前確認: 書籍検索が正常動作していること（ブラウザで確認）
.\scripts\demo-inject-fault.ps1 -Scenario us3-db-stop
```

確認ポイント:

1. SRE Agent インシデント起票（DB ハートビート断絶の検知）
2. pg_auto_failover によるフェイルオーバー完了イベントが SRE Agent タイムラインに記録されること
3. フェイルオーバー中および完了後も書籍検索 API が正常に応答すること（ブラウザで確認）

---

### 4.5 シナリオ US5: 自然言語システム状態照会

**期待結果**: SRE Agent のチャットインターフェースで 30 秒以内に回答

SRE Agent ポータル → **Chat** で以下の質問を順番に試す:

```
「現在のシステム全体の健全性ステータスを教えて」
「直近のアラートの原因と対応状況を教えて」
「書籍検索が遅い原因を調査して」
「過去 1 時間で最もエラーが多かったコンポーネントは？」
「rg-library-vmss-prod の過去 7 日間のインシデント件数と平均解消時間を教えて」
```

確認ポイント:
- 各質問に 30 秒以内に回答が返ること
- Log Analytics のデータを参照した具体的な数値が含まれること

---

### 4.6 シナリオ US6: 動的しきい値アラート比較

**期待結果**: ネットワーク遅延を注入すると「動的しきい値のみ発報・静的は発報しない」状況が Azure Portal で確認できる

**事前確認**:

- Azure Portal → Monitor → **アラート** を開いておく
- `alert-api-response-dynamic-prod` と `alert-api-response-static-prod` の両方が表示されていること

```powershell
.\scripts\demo-inject-fault.ps1 -Scenario us6-network-delay
```

確認ポイント:

1. `alert-api-response-dynamic-prod` のみ発報すること
2. `alert-api-response-static-prod` は発報しないこと（静的しきい値: 3000ms 未満のため）
3. Azure Portal のグラフで**青い許容帯域（動的しきい値）** と測定値折れ線が表示されること
4. SRE Agent が「通常より遅いが静的基準は超えていない」異常を検知・報告すること

---

### 4.7 シナリオ US7: 日次ヘルスチェック Teams 通知

**期待結果**: 毎朝 08:00 JST（= 23:00 UTC 前日）に Teams チャンネルへ自動レポートが投稿される

**手動即時実行**:

1. SRE Agent ポータル → **Scheduled Tasks** → `daily-health-check-library-prod`
2. 「Run now」をクリック
3. Teams チャンネルに以下が含まれるメッセージが届くことを確認:

| 確認項目 | 期待内容 |
|---------|---------|
| 全コンポーネント稼働状態 | 🟢 / 🟡 / 🔴 のステータス表示 |
| 直近 24 時間アラート件数 | 具体的な件数（0 件でも OK） |
| CPU 使用率前日比較 | 昨日の平均値との差分 |
| エラー率前日比較 | 昨日の平均値との差分 |
| 推奨アクション | 異常がある場合のみ表示 |
| フッター | "Sent by Azure SRE Agent" |

---

### 4.8 デモ後の環境復元

> **重要**: US8 のスパイク負荷テストではオートスケールが発動して VMSS インスタンスが最大 10 台まで増加します。  
> デモ終了後・翌日のデモ前に必ずこの手順で環境を元の状態（インスタンス 2 台・全台 Running・AGW Running）に戻してください。  
> 復元を怠ると **停止中インスタンスの課金が継続**し、次回デモが失敗します。

#### ステップ 0: 現状確認

```powershell
$rg = "rg-library-vmss-prod"

# DB VM の電源状態（2 台を名前付きで一覧表示）
Write-Host "`n=== DB VM ===" -ForegroundColor Cyan
az vm list -g $rg -d `
  --query "[?name=='vm-db-primary-prod' || name=='vm-db-replica-prod'].{resourceName:name, powerState:powerState}" `
  -o table 2>&1

# backend VMSS インスタンス数と電源状態（--expand instanceView が必須）
Write-Host "`n=== Backend VMSS ===" -ForegroundColor Cyan
az vmss list-instances -g $rg -n vmss-backend-prod --expand instanceView `
  --query "[].{vmssName:'vmss-backend-prod', instanceId:instanceId, powerState:instanceView.statuses[?starts_with(code,'PowerState')].displayStatus|[0]}" `
    -o table 2>&1

# frontend VMSS インスタンス数と電源状態（--expand instanceView が必須）
Write-Host "`n=== Frontend VMSS ===" -ForegroundColor Cyan
az vmss list-instances -g $rg -n vmss-frontend-prod --expand instanceView `
  --query "[].{vmssName:'vmss-frontend-prod', instanceId:instanceId, powerState:instanceView.statuses[?starts_with(code,'PowerState')].displayStatus|[0]}" `
    -o table 2>&1

# Application Gateway の状態
Write-Host "`n=== Application Gateway ===" -ForegroundColor Cyan
az network application-gateway show -g $rg -n agw-library-vmss-prod `
  --query "{resourceName:name, currentState:operationalState}" -o table 2>&1
```

各表の `resourceName` / `vmssName` で対象を、`powerState` / `currentState` で現在の状態を確認します。停止中の場合、VM・VMSS には `VM deallocated`、Application Gateway には `Stopped` と表示されます。

**期待する正常状態**:
- DB VM（primary/replica）: `VM running`
- backend VMSS インスタンス: 2 台、両方 `VM running`
- frontend VMSS インスタンス: 2 台、両方 `VM running`
- AGW: `Running`

> **⚠️ MCAPS 自動停止について**: このサブスクリプションには Microsoft MCAPS による**毎晩 00:50 JST の自動停止ポリシー**が適用されています。DB VM・両 VMSS・AGW がすべて deallocated/Stopped になるため、デモ当日の朝に必ずこの手順全体を実行してください。

---

#### ステップ 1: yes プロセスの停止（スパイク負荷の即時終了）

`sleep 660`（11 分）前に手動でクリーンアップする場合のみ実行します。  
既に 11 分経過している場合はスキップしてください。

```powershell
$rg   = "rg-library-vmss-prod"
$vmss = "vmss-backend-prod"
$ids  = az vmss list-instances -g $rg -n $vmss --query "[].instanceId" -o tsv 2>&1

foreach ($id in ($ids -split "`n" | Where-Object { $_ -match '^\d+$' })) {
    az vmss run-command invoke -g $rg -n $vmss `
        --instance-id $id --command-id RunShellScript `
        --scripts "pkill yes; echo cleanup_ok" `
        --query "value[0].message" -o tsv 2>&1
}
```

---

#### ステップ 2: VMSS インスタンス数を 2 台に戻す

オートスケールで台数が増加している場合（3 台以上）に実行します。  
`az vmss scale` は余剰インスタンスを削除します（最新インスタンス ID から順に削除）。

> **背景**: 6/23 の検証では CPU ストレス 11 分間で autoscale が 3 回発動し、2 台 → 5 台以上に増加しました。  
> クールダウン PT10M・スケールイン閾値 CPU<30% の設定では自動回復に 80 分以上かかるため、手動スケールダウンが必要です。

```powershell
$rg   = "rg-library-vmss-prod"
$vmss = "vmss-backend-prod"

# 現在のインスタンス数確認
$current = az vmss show -g $rg -n $vmss --query "sku.capacity" -o tsv 2>&1
Write-Host "現在: $current 台"

if ([int]$current -gt 2) {
    az vmss scale -g $rg -n $vmss --new-capacity 2 2>&1
    Write-Host "2 台にスケールダウンしました"
} else {
    Write-Host "既に 2 台以下です（スキップ）"
}
```

---

#### ステップ 3: 全 VM・VMSS の起動（deallocated の場合）

Chaos Studio の実験、手動停止、または **MCAPS 自動停止**（毎晩 00:50 JST）により、DB VM・両 VMSS が `VM deallocated` になります。  
**DB VM を先に起動してください**（Spring Boot は起動時に DB 接続を確立するため、DB が先に Ready である必要があります）。

**3-1. DB VM の起動**

```powershell
$rg = "rg-library-vmss-prod"

# DB primary / replica を起動（並列で送信）
az vm start -g $rg -n vm-db-primary-prod --no-wait 2>&1
az vm start -g $rg -n vm-db-replica-prod  --no-wait 2>&1
Write-Host "DB VM 起動コマンド送信完了。VM running になるまで 1〜3 分待ちます..."

# 起動確認
Start-Sleep -Seconds 90
az vm show -g $rg -n vm-db-primary-prod -d --query "{name:name, power:powerState}" -o table 2>&1
az vm show -g $rg -n vm-db-replica-prod  -d --query "{name:name, power:powerState}" -o table 2>&1
```

**3-2. backend VMSS の起動**

```powershell
$rg   = "rg-library-vmss-prod"
$vmss = "vmss-backend-prod"
$ids  = az vmss list-instances -g $rg -n $vmss --query "[].instanceId" -o tsv 2>&1

# deallocated のインスタンスを起動
az vmss start -g $rg -n $vmss `
    --instance-ids ($ids -split "`n" | Where-Object { $_ -match '^\d+$' }) 2>&1
Write-Host "backend VMSS 起動コマンド送信完了。"
```

**3-3. frontend VMSS の起動**

```powershell
$rg   = "rg-library-vmss-prod"
$vmss = "vmss-frontend-prod"
$ids  = az vmss list-instances -g $rg -n $vmss --query "[].instanceId" -o tsv 2>&1

# deallocated のインスタンスを起動
az vmss start -g $rg -n $vmss `
    --instance-ids ($ids -split "`n" | Where-Object { $_ -match '^\d+$' }) 2>&1
Write-Host "frontend VMSS 起動コマンド送信完了。VM running になるまで 1〜2 分待ちます..."
```

---

#### ステップ 4: Application Gateway の起動（Stopped の場合）

コスト節約や Chaos 実験で AGW が `Stopped` になった場合に実行します。  
起動には **3〜5 分**かかります。

```powershell
$rg = "rg-library-vmss-prod"

$agwState = az network application-gateway show -g $rg -n agw-library-vmss-prod `
    --query "operationalState" -o tsv 2>&1
Write-Host "現在の AGW 状態: $agwState"

if ($agwState -ne "Running") {
    Write-Host "AGW を起動中...（3〜5 分かかります）"
    az network application-gateway start -g $rg -n agw-library-vmss-prod 2>&1
    Write-Host "AGW 起動完了"
} else {
    Write-Host "AGW は既に Running です（スキップ）"
}
```

---

#### ステップ 5: Spring Boot アプリの確認と再起動

インスタンスが `VM running` であってもアプリが起動していない場合（AGW バックエンドが Unhealthy）があります。  
サービス名は `library-app`（systemd ユニット: `/etc/systemd/system/library-app.service`）です。

```powershell
$rg   = "rg-library-vmss-prod"
$vmss = "vmss-backend-prod"

# アプリ状態確認（1 台目のインスタンスで確認）
$firstId = (az vmss list-instances -g $rg -n $vmss --query "[0].instanceId" -o tsv 2>&1).Trim()
az vmss run-command invoke -g $rg -n $vmss `
    --instance-id $firstId --command-id RunShellScript `
    --scripts "systemctl is-active library-app; curl -sk http://localhost:8080/actuator/health | head -c 100" `
    --query "value[0].message" -o tsv 2>&1
```

**アプリが `inactive` の場合**: 再起動します。

```powershell
$ids = az vmss list-instances -g $rg -n $vmss --query "[].instanceId" -o tsv 2>&1

foreach ($id in ($ids -split "`n" | Where-Object { $_ -match '^\d+$' })) {
    az vmss run-command invoke -g $rg -n $vmss `
        --instance-id $id --command-id RunShellScript `
        --scripts "systemctl start library-app; sleep 30; systemctl is-active library-app" `
        --query "value[0].message" -o tsv 2>&1
    Write-Host "inst$id アプリ再起動完了"
}
```

---

#### ステップ 6: 復元完了確認

```powershell
$rg = "rg-library-vmss-prod"

# AGW バックエンドヘルス確認
az network application-gateway show-backend-health `
    -g $rg -n agw-library-vmss-prod `
    --query "backendAddressPools[0].backendHttpSettingsCollection[0].servers[].{addr:address, health:health}" `
    -o table 2>&1

# エンドポイント疎通確認
$agwIp = az network public-ip show -g $rg -n pip-agw-prod --query "ipAddress" -o tsv 2>&1
Invoke-RestMethod -Uri "https://$agwIp/api/actuator/health" -SkipCertificateCheck 2>&1 | ConvertTo-Json
```

**期待する正常状態**:
- バックエンドヘルス: 全サーバーが `Healthy`
- `/api/actuator/health`: **401 Unauthorized** — 認証なしアクセスのため正常（アプリが起動・応答している証拠）  
  ※ アプリが停止している場合は 502/503 または接続タイムアウトになります

---

#### 復元手順クイックリファレンス（コピペ用）

```powershell
# 一括復元スクリプト（デモ当日の朝・デモ後に毎回実行）
# ⚠️ MCAPS 自動停止（毎晩 00:50 JST）により全リソースが停止します
$rg = "rg-library-vmss-prod"

# 1. DB VM 起動（Spring Boot の起動前に DB が必要なため最初に実施）
az vm start -g $rg -n vm-db-primary-prod --no-wait 2>&1
az vm start -g $rg -n vm-db-replica-prod  --no-wait 2>&1
Write-Host "[1/5] DB VM 起動中..."
Start-Sleep -Seconds 90

# 2. backend VMSS スケールダウン（2 台に戻す）
$cap = az vmss show -g $rg -n vmss-backend-prod --query "sku.capacity" -o tsv 2>&1
if ([int]$cap -gt 2) { az vmss scale -g $rg -n vmss-backend-prod --new-capacity 2 2>&1 }

# 3. backend VMSS 全インスタンス起動
$ids = az vmss list-instances -g $rg -n vmss-backend-prod --query "[].instanceId" -o tsv 2>&1
az vmss start -g $rg -n vmss-backend-prod `
    --instance-ids ($ids -split "`n" | Where-Object { $_ -match '^\d+$' }) 2>&1
Write-Host "[2/5] backend VMSS 起動中..."

# 4. frontend VMSS 全インスタンス起動
$ids = az vmss list-instances -g $rg -n vmss-frontend-prod --query "[].instanceId" -o tsv 2>&1
az vmss start -g $rg -n vmss-frontend-prod `
    --instance-ids ($ids -split "`n" | Where-Object { $_ -match '^\d+$' }) 2>&1
Write-Host "[3/5] frontend VMSS 起動中..."

# 5. AGW 起動（Stopped の場合のみ）
$s = az network application-gateway show -g $rg -n agw-library-vmss-prod --query "operationalState" -o tsv 2>&1
if ($s -ne "Running") {
    Write-Host "[4/5] AGW 起動中...（3〜5 分かかります）"
    az network application-gateway start -g $rg -n agw-library-vmss-prod 2>&1
} else {
    Write-Host "[4/5] AGW は既に Running（スキップ）"
}

Write-Host "[5/5] 復元コマンド送信完了。3〜5 分後に全コンポーネントが正常状態に戻ります。"
Write-Host "確認: az network application-gateway show-backend-health -g $rg -n agw-library-vmss-prod --query 'backendAddressPools[0].backendHttpSettingsCollection[0].servers[].{addr:address, health:health}' -o table"
```

---

## 5. 環境の削除

> **注意**: SRE Agent 関連リソースのみ削除します。図書館書籍検索システム本体（`rg-library-vmss-prod`）は削除しません。

### 5.1 SRE Agent RG の削除

```powershell
# rg-sre-shared-prod ごと削除（SRE Agent リソース一式が削除される）
az group delete --name rg-sre-shared-prod --yes --no-wait

Write-Host "rg-sre-shared-prod の削除を開始しました（非同期）"
```

### 5.2 rg-library-vmss-prod 内の AIOps 追加リソースの削除

> **最初に一度だけ実行** — 以降の 5.2.x コマンドはすべてこの変数を使います。

```powershell
# ── 共通変数 ──────────────────────────────────────────────
$subscriptionId = (az account show --query id -o tsv)
$rg             = "rg-library-vmss-prod"
Write-Host "Subscription : $subscriptionId"
Write-Host "Resource Group: $rg"
```

#### 5.2.1 アラートルールの削除

```powershell

# $rg・$subscriptionId は 5.2 冒頭で設定済み
$alerts = @(
    "alert-api-response-dynamic-prod",
    "alert-cpu-dynamic-prod",
    "alert-api-response-static-prod",
    "alert-cpu-static-prod"
)

foreach ($alert in $alerts) {
    az monitor metrics alert delete `
      --name $alert `
      --resource-group $rg `
    && Write-Host "削除完了: $alert" `
    || Write-Host "スキップ（存在しない）: $alert"
}
```

#### 5.2.2 VMSS オートスケーリング設定の削除

```powershell
# 標準オートスケール設定を削除
az monitor autoscale delete `
  --name autoscale-vmss-backend-prod `
  --resource-group $rg

# 予測オートスケールのみ削除する場合（標準ルールを残したい場合）は、
# Bicep で scaleMode=ForecastOnly に戻して再デプロイするか、
# Azure Portal から手動で無効化してください。
```

#### 5.2.3 Chaos Studio ターゲット・実験の削除

```powershell
# 実験の停止（実行中の場合）
$experiments = @(
    "exp-backend-vm-stop-prod",
    "exp-backend-cpu-pressure-prod",
    "exp-backend-memory-pressure-prod",
    "exp-api-network-delay-prod",
    "exp-db-primary-stop-prod"
)

foreach ($exp in $experiments) {
    az rest --method DELETE `
      --url "https://management.azure.com/subscriptions/$subscriptionId/resourceGroups/$rg/providers/Microsoft.Chaos/experiments/$exp`?api-version=2024-01-01" `
    && Write-Host "削除完了: $exp" `
    || Write-Host "スキップ（存在しない）: $exp"
}
```

#### 5.2.4 SRE Agent RBAC ロール割り当ての削除

```powershell
# SRE Agent プリンシパル ID を事前に記録しておくこと（削除後は取得不可）
$srePrincipalId = "<記録しておいた SRE Agent マネージドアイデンティティのプリンシパル ID>"

az role assignment delete `
  --assignee $srePrincipalId `
  --resource-group $rg
```

### 5.3 削除完了確認

```powershell
# SRE Agent RG が削除されていること
az group show --name rg-sre-shared-prod 2>&1
# → (error) could not be found

# rg-library-vmss-prod にアラートルールが残っていないこと
az monitor metrics alert list --resource-group rg-library-vmss-prod --query "[].name" -o table
# → 空またはデモ追加分以外のアラートのみ表示
```

---

## 6. トラブルシューティング

| 症状 | 原因 | 対処 |
|------|------|------|
| 動的しきい値アラートが発報されない | 学習データ不足（3 日 / 30 サンプル未満） | Section 3.7.2 のウォームアップスクリプトを数日間実行してデータを蓄積する |
| 予測スケーリンググラフが Azure Portal に表示されない | 7 日未満のデータ | 引き続き Section 3.7.2 のウォームアップを継続し蓄積を待つ |
| SRE Agent が `rg-library-vmss-prod` のリソースを認識しない | RBAC ロール未付与 / プロパゲート遅延 | `sre-agent-rbac.bicep` を再実行。反映まで最大 30 分かかることがある |
| SRE Agent ポータルが開けない | SRE Agent リソースのプロビジョニング未完了 | Azure Portal でデプロイ状態が Succeeded になるまで待機（最大 10 分） |
| Chaos Studio 実験が失敗する（ターゲット未登録エラー） | `chaos-studio.bicep` のデプロイ未完了 | Azure Portal → Chaos Studio → ターゲット管理 で対象リソースのターゲット登録状態を確認 |
| Agent-Based Faults（CPU pressure / Network Delay）が失敗 | Chaos Agent 拡張機能がインストールされていない | `enableAgentBasedFaults=true` で `chaos-studio.bicep` を再デプロイ |
| ChaosLinuxAgent が `NotReady/-1` のまま変わらない | Ubuntu 22.04 に libssl1.1 が存在しない（ChaosLinuxAgent 1.0.x は Ubuntu 20.04 向けビルド） | `chaos-studio.bicep` の `InstallLibssl11` CustomScript が実行されているか確認。`az vmss get-instance-view` で `InstallLibssl11: ProvisioningState/succeeded` を確認すること |
| ChaosAgent ログに `No auth identity found. auth.msi.clientid or auth.cert.subject required` が出る | `chaos-studio.bicep` の settings キー名が古い（`managedIdentityClientId` など） | settings に `'auth.msi.clientid'` キーが設定されていることを確認（ChaosLinuxAgent 1.0.449 以降で必須） |
| ChaosAgent ログに `Failed to fetch msi token` が出る | Backend VMSS に `id-chaos-agent-prod` が割り当てられていない | `az vmss identity assign --resource-group rg-library-vmss-prod --name vmss-backend-prod --identities $(az identity show -g rg-library-vmss-prod -n id-chaos-agent-prod --query "id" -o tsv)` で再割り当て |
| 実験実行時に `Unable to find healthy agents for target Instances: X,Y` が出る | `backendVmssInstanceIds` に存在しないインスタンス ID が指定されている | `az vmss list-instances -g rg-library-vmss-prod -n vmss-backend-prod --query "[].instanceId"` で現在の ID を確認し、`chaos-studio.bicep` を `backendVmssInstanceIds=[X,Y]` で再デプロイ |
| Section 4.1 スパイク負荷実行後も CPU が上がらない | run-command の実行エラー、または yes プロセスが起動していない | `az vmss run-command invoke ... --scripts "ps aux \| grep yes"` でプロセス稼働を確認。失敗時は `demo-inject-fault.ps1 -Scenario us2-cpu-pressure` でフォールバック |
| Teams にメッセージが届かない | Teams コネクタの OAuth トークン切れ | SRE Agent ポータル → Connectors → Microsoft Teams → 再認証（Reconnect） |
| US8 で 10 分以内にクローズドループが完結しない | VMSS スケールアウトに時間がかかっている | オートスケールの冷却時間を短縮（Azure Portal → オートスケール → 詳細設定 → クールダウン: 60s） |
| SRE Agent が英語以外で応答しない | SRE Agent インターフェースは英語のみ | 日本語で質問しても回答は英語になります。仕様として認識してください |
| デモ翌日に `https://<AGW-IP>` へアクセスできない | AGW が `Stopped` 状態になっている（Chaos 実験・コスト節約停止の影響） | Section 4.8 ステップ 4 の AGW 起動コマンドを実行。起動に 3〜5 分かかる |
| AGW バックエンドが全台 `Unhealthy` | VMSS インスタンスが `VM deallocated`（Chaos 実験 US1 後に発生） | Section 4.8 ステップ 3 の `az vmss start` を実行。起動後にアプリ確認も行うこと |
| VMSS インスタンスが起動しても Spring Boot が応答しない | `library-app` サービスが `inactive`（`VM deallocated` からの再起動後に発生） | Section 4.8 ステップ 5 の `systemctl start library-app` を run-command で実行 |
| デモ後に VMSS が 10 台のまま残っている | オートスケール（CPU > 70%）が複数回発動しスケールアウト。スケールインは 1 台/10 分のため自動回復に 80 分以上かかる | Section 4.8 ステップ 2 の `az vmss scale --new-capacity 2` で即時スケールダウン |

---

## 7. 付録

### 7.1 新規作成リソース一覧

| リソース | 種別 | RG | リージョン |
|---------|------|-----|----------|
| `rg-sre-shared-prod` | Resource Group | — | `eastus2` |
| `sre-agent-library-vmss-prod` | SRE Agent | `rg-sre-shared-prod` | `eastus2` |
| `id-chaos-agent-prod` | User-Assigned Managed Identity | `rg-library-vmss-prod` | Japan East |
| `alert-api-response-dynamic-prod` | Metric Alert | `rg-library-vmss-prod` | Japan East |
| `alert-cpu-dynamic-prod` | Metric Alert | `rg-library-vmss-prod` | Japan East |
| `alert-api-response-static-prod` | Metric Alert | `rg-library-vmss-prod` | Japan East |
| `alert-cpu-static-prod` | Metric Alert | `rg-library-vmss-prod` | Japan East |
| `autoscale-vmss-backend-prod` | Autoscale | `rg-library-vmss-prod` | Japan East |
| `exp-backend-vm-stop-prod` | Chaos Experiment | `rg-library-vmss-prod` | Japan East |
| `exp-backend-cpu-pressure-prod` | Chaos Experiment | `rg-library-vmss-prod` | Japan East |
| `exp-api-network-delay-prod` | Chaos Experiment | `rg-library-vmss-prod` | Japan East |
| `exp-db-primary-stop-prod` | Chaos Experiment | `rg-library-vmss-prod` | Japan East |

### 7.2 SRE Agent RBAC ロール割り当て一覧

| ロール | スコープ | 用途 |
|-------|---------|------|
| Monitoring Reader | `rg-library-vmss-prod` | ログ・メトリクス読み取り |
| Reader | `rg-library-vmss-prod` | リソース一覧・状態参照 |
| Virtual Machine Contributor | `rg-library-vmss-prod` | VM / VMSS 操作（インシデント自動修復用） |
| Key Vault Secrets User | Key Vault スコープ | 接続文字列等のシークレット参照 |

### 7.3 デモシナリオ早見表

| シナリオ | コマンド / 操作 | 期待所要時間 | 優先度 |
|---------|--------------|------------|--------|
| US8 横断 E2E【メイン】 | Section 4.1 の PowerShell スパイク負荷コマンド | 10 分 | P1（必須） |
| US1 インシデント検知 | `.\scripts\demo-inject-fault.ps1 -Scenario us1-backend-stop` | 5 分 | P1 |
| US2 パフォーマンス劣化 | `.\scripts\demo-inject-fault.ps1 -Scenario us2-cpu-pressure` | 5 分 | P2 |
| US3 DB フェイルオーバー | `.\scripts\demo-inject-fault.ps1 -Scenario us3-db-stop` | 5 分 | P3 |
| US5 自然言語照会 | SRE Agent チャット（質問 5 問） | 3 分 | P3 |
| US6 動的しきい値比較 | `.\scripts\demo-inject-fault.ps1 -Scenario us6-network-delay` | 5 分 | P2 |
| US7 日次 Teams 通知 | SRE Agent → Scheduled Tasks → Run now | 1 分 | P2 |

### 7.4 関連ドキュメント

| ドキュメント | 用途 |
|------------|------|
| [deploy-guide.md](deploy-guide.md) | 図書館書籍検索システム（001）のデプロイ手順 |
| [specs/002-aiops-sre-agent-demo/spec.md](specs/002-aiops-sre-agent-demo/spec.md) | AIOps デモ機能仕様書 |
| [specs/002-aiops-sre-agent-demo/plan.md](specs/002-aiops-sre-agent-demo/plan.md) | AIOps デモ実装計画書 |
| [specs/002-aiops-sre-agent-demo/tasks.md](specs/002-aiops-sre-agent-demo/tasks.md) | AIOps デモ実装タスクリスト |
| [docs/adr/ADR.md](docs/adr/ADR.md) | アーキテクチャ決定記録（ADR-017〜026 が本フィーチャー関連） |
