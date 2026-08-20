# インフラ契約仕様: AIOps / SRE Agent デモユースケース

**フィーチャー**: 002-aiops-sre-agent-demo  
**作成日**: 2026-06-11

本フィーチャーが外部（Azure プラットフォーム）に対して公開・依存するインターフェース契約を定義する。新規追加コンポーネントのみを記述し、既存の `001-library-book-search` インフラは変更なしで流用する。

---

## 1. Bicep モジュール契約

### 1.1 `infra/modules/sre-agent.bicep`（新規）

SRE Agent リソースを `rg-sre-shared-prod` にデプロイするモジュール。

**パラメーター**:

| 名前 | 型 | 必須 | 説明 |
|------|----|------|------|
| `location` | string | ✅ | デプロイリージョン（SRE Agent は Japan East 非対応のため `eastus` 等の対応リージョンを指定） |
| `env` | string | ✅ | 環境識別子（`prod`） |
| `targetResourceGroupName` | string | ✅ | 監視対象 RG（`rg-library-vmss-prod`） |
| `logAnalyticsWorkspaceId` | string | ✅ | `law-library-vmss-prod` のリソース ID |
| `appInsightsId` | string | ✅ | `appi-library-vmss-prod` のリソース ID |

**出力**:

| 名前 | 型 | 説明 |
|------|----|------|
| `sreAgentManagedIdentityPrincipalId` | string | RBAC 割り当てに使用するプリンシパル ID |
| `sreAgentResourceId` | string | SRE Agent のリソース ID |

---

### 1.2 `infra/modules/sre-agent-rbac.bicep`（新規）

SRE Agent マネージドアイデンティティへのクロス RG RBAC ロール割り当てモジュール。`rg-library-vmss-prod` スコープで実行。

**パラメーター**:

| 名前 | 型 | 必須 | 説明 |
|------|----|------|------|
| `sreAgentPrincipalId` | string | ✅ | SRE Agent マネージドアイデンティティのプリンシパル ID |
| `keyVaultName` | string | ✅ | Key Vault 名（Key Vault Secrets User 付与対象） |

**付与するロール割り当て**:
- Monitoring Reader（RG スコープ）
- Reader（RG スコープ）
- Virtual Machine Contributor（RG スコープ）
- Key Vault Secrets User（Key Vault スコープ）

---

### 1.3 `infra/modules/aiops-alert-rules.bicep`（新規）

動的しきい値アラートルールおよび比較用静的アラートルールを `rg-library-vmss-prod` にデプロイするモジュール。

**パラメーター**:

| 名前 | 型 | 必須 | 説明 |
|------|----|------|------|
| `location` | string | ✅ | デプロイリージョン |
| `env` | string | ✅ | 環境識別子 |
| `appInsightsId` | string | ✅ | Application Insights のリソース ID |
| `backendVmssId` | string | ✅ | Backend VMSS のリソース ID |
| `actionGroupId` | string | ✅ | `ag-library-vmss-prod` のリソース ID |
| `staticResponseTimeThresholdMs` | int | ✅ | 静的アラートのレスポンスタイムしきい値（ms）デフォルト 3000 |
| `staticCpuThresholdPercent` | int | ✅ | 静的アラートの CPU しきい値（%）デフォルト 80 |

**作成されるリソース**:
- `alert-api-response-dynamic-${env}`: 動的しきい値（レスポンスタイム）
- `alert-cpu-dynamic-${env}`: 動的しきい値（CPU）
- `alert-api-response-static-${env}`: 静的しきい値（レスポンスタイム、比較用）
- `alert-cpu-static-${env}`: 静的しきい値（CPU、比較用）

---

### 1.4 `infra/modules/predictive-autoscale.bicep`（新規）

Backend VMSS の予測オートスケーリング設定を更新するモジュール。

**パラメーター**:

| 名前 | 型 | 必須 | 説明 |
|------|----|------|------|
| `backendVmssName` | string | ✅ | Backend VMSS 名 |
| `location` | string | ✅ | リージョン |
| `env` | string | ✅ | 環境識別子 |
| `scaleMode` | string | ✅ | `Enabled` または `ForecastOnly` |
| `minInstances` | int | ✅ | 最小インスタンス数（デフォルト 2） |
| `maxInstances` | int | ✅ | 最大インスタンス数（デフォルト 4） |

---

### 1.5 `infra/modules/chaos-studio.bicep`（新規）

Azure Chaos Studio のターゲットと実験を定義するモジュール。

**パラメーター**:

| 名前 | 型 | 必須 | 説明 |
|------|----|------|------|
| `location` | string | ✅ | リージョン |
| `env` | string | ✅ | 環境識別子 |
| `backendVmssName` | string | ✅ | Backend VMSS 名 |
| `dbPrimaryVmName` | string | ✅ | DB プライマリ VM 名 |
| `enableAgentBasedFaults` | bool | ❌ | Agent-Based Faults（CPU pressure 等）を有効化するか（デフォルト false） |

---

## 2. デプロイスクリプト契約

### 2.1 `infra/deploy-phase3-aiops.ps1`（新規）

AIOps デモ環境をデプロイするスクリプト。

**前提条件**:
- `rg-library-vmss-prod` が存在し、図書館システムがデプロイ済みであること
- Azure CLI で対象サブスクリプションにログイン済みであること

**実行順序**:
1. `rg-sre-shared-prod` を作成
2. `sre-agent.bicep` をデプロイ
3. `sre-agent-rbac.bicep` を `rg-library-vmss-prod` スコープで実行
4. `aiops-alert-rules.bicep` をデプロイ
5. `predictive-autoscale.bicep` をデプロイ（`scaleMode=ForecastOnly`）
6. Chaos Studio ターゲット登録（Service-Direct のみ）
7. デプロイ完了メッセージ表示

---

## 3. デモ実行スクリプト契約

### 3.1 `scripts/demo-inject-fault.ps1`（新規）

デモ実演者が障害を注入するスクリプト。Chaos Studio の Experiment を実行するか、`az vm stop` を直接実行する。

**パラメーター**:

| 名前 | 型 | 説明 |
|------|----|------|
| `-Scenario` | string | `us1-backend-stop` / `us2-cpu-pressure` / `us3-db-stop` / `us6-network-delay` |
| `-DryRun` | switch | 実際には実行せず操作内容を表示 |

**US8 横断デモ注意**: US8 の高負荷注入は `demo-generate-load.sh --pattern spike` で実行する（スクリプトではなく実障 HTTP 負荷）。CPU pressure を利用する場合のみ `-Scenario us2-cpu-pressure` を代替手段として使用する。

**安全制約**:
- 常に `rg-library-vmss-prod` スコープに限定
- 実行前に確認プロンプトを表示
- `--DryRun` フラグがない限り実行しない

### 3.2 `scripts/demo-warmup-load.sh`（新規）

動的しきい値アラートと予測オートスケーリングの**学習データ蓄積専用**スクリプト。  
平常時を模擬した一定ペースのトラフィックを継続的に生成する（`curl` または `k6` ベース）。

**パラメーター**:

| 名前 | 型 | 説明 |
|------|----|------|
| `TARGET_URL` | env var | バックエンド API のベース URL |
| `DURATION_MIN` | env var | 実行継続時間（分）デフォルト 120 |
| `RPS` | env var | 1 秒あたりリクエスト数（デフォルト 10 / 平常帯域を想定） |

**使用例（フェーズ 2 学習データ蓄積）**:
```bash
export TARGET_URL="https://<AGW-パブリックIP>/api"
export DURATION_MIN=120   # 2 時間分の平常トラフィック
export RPS=10
bash scripts/demo-warmup-load.sh
```

> **目的**: `demo-spike-load.sh` とは**別プロセス**で実行し、平常時ベースラインを形成する。US8 デモ用スパイクとは混在させない。

---

### 3.3 `scripts/demo-spike-load.sh`（新規）

**US8 横断 E2E デモ専用**の高負荷注入スクリプト。  
短時間で CPU 使用率を急激に上昇させ、Azure Monitor アラート発報 → SRE Agent 検知 → VMSS スケールアウトのクローズドループを実証する。

**パラメーター**:

| 名前 | 型 | 説明 |
|------|----|------|
| `TARGET_URL` | env var | バックエンド API のベース URL |
| `DURATION_MIN` | env var | スパイク注入継続時間（分）デフォルト 15 |
| `RPS` | env var | 1 秒あたりリクエスト数（デフォルト 200 / 通常の約 20 倍） |

**使用例（US8 デモ当日）**:
```bash
export TARGET_URL="https://<AGW-パブリックIP>/api"
export DURATION_MIN=15
export RPS=200
bash scripts/demo-spike-load.sh
```

> **目的**: `demo-warmup-load.sh` とは**別スクリプト**として独立管理し、デモ当日のみ実行する。フォールバックとして `demo-inject-fault.ps1 -Scenario us2-cpu-pressure` も使用可。

---

## 4. SRE Agent ポータル設定契約（Bicep 外、手動設定）

US7 の日次ヘルスチェック通知は SRE Agent のネイティブ機能で完結するため、Bicep リソースは追加しない。  
以下のポータル操作を `deploy-phase3-aiops.ps1` 完了後に手動で実施する（または quickstart.md の手順に従う）。

### 4.1 Teams コネクタ設定

| 設定項目 | 値 |
|---------|-----|
| 設定場所 | SRE Agent ポータル > Builder > Connectors > Microsoft Teams |
| 操作 | 「Connect」ボタン → Microsoft アカウント（Teams 管理者または担当チームアカウント）で OAuth サインイン |
| 通知先チャネル | デモ用 Teams チャネル（例: `図書館システム運用`）を選択 |
| フッター設定 | 既定で有効（「Sent by Azure SRE Agent」タイムスタンプ付き） |

**前提**: OAuth サインインするアカウントが対象 Teams チャネルへの投稿権限を持っていること

### 4.2 Scheduled Task 登録

| 設定項目 | 値 |
|---------|-----|
| 設定場所 | SRE Agent ポータル > 左サイドバー > スケジュールされたタスク > 新規作成 |
| タスク名 | `daily-health-check-library-prod` |
| スケジュール | 毎日 23:00 UTC（= 08:00 JST） |
| 実行モード | レビューモード（デモ準備中）→ 確認後に自律モードへ切り替え可 |
| タスク手順 | `rg-library-vmss-prod` 内の全コンポーネント（Frontend VMSS・Backend VMSS・DB VM primary/standby）の正常性を確認する。過去 24 時間以内の再起動・CPU 使用率 80% 超・エラー率 1% 超を報告し、前日平均と比較して結果を Teams チャネルに投稿する。 |
