# データモデル: AIOps / SRE Agent デモユースケース

**フィーチャー**: 002-aiops-sre-agent-demo  
**作成日**: 2026-06-11

---

## 概要

本フィーチャーは新規データストアを持たない。すべてのデータは Azure Monitor / Log Analytics / Application Insights に格納され、SRE Agent が参照する。以下のモデルは「SRE Agent が扱う論理エンティティ」と「Bicep で定義するインフラ構成エンティティ」を記述する。

---

## 1. インフラ構成エンティティ

### 1.1 SreAgentDeployment

SRE Agent 本体のデプロイ情報。

| フィールド | 型 | 値 |
|-----------|----|----|
| resourceGroupName | string | `rg-sre-shared-prod` |
| location | string | `eastus`（SRE Agent は Japan East 非対応のため米国東部を使用） |
| managedIdentityName | string | `id-sre-agent-prod`（自動生成） |

### 1.2 RbacAssignment

SRE Agent マネージドアイデンティティに付与するロール割り当て。

| ロール名 | スコープ | 用途 |
|---------|---------|------|
| Monitoring Reader | `rg-library-vmss-prod`（RG スコープ） | メトリクス・アラート読み取り |
| Reader | `rg-library-vmss-prod`（RG スコープ） | リソース情報読み取り |
| Virtual Machine Contributor | `rg-library-vmss-prod`（RG スコープ） | VM / VMSS 再起動・スケール操作 |
| Key Vault Secrets User | `rg-library-vmss-prod` 内の Key Vault（`kv-prod-*`） | ランブック用シークレット参照 |

### 1.3 AlertRule（動的しきい値）

`rg-library-vmss-prod` に作成するアラートルール。

| フィールド | レスポンスタイム用 | CPU 用 |
|-----------|-----------------|--------|
| name | `alert-api-response-dynamic-prod` | `alert-cpu-dynamic-prod` |
| targetResource | Application Insights `appi-library-vmss-prod` | Backend VMSS |
| metricName | `requests/duration` | `Percentage CPU` |
| thresholdType | Dynamic | Dynamic |
| sensitivity | Medium | Medium |
| aggregationType | Average | Average |
| operator | GreaterThan | GreaterThan |
| evaluationFrequency | PT5M | PT5M |
| windowSize | PT1H | PT1H |
| actionGroupId | `ag-library-vmss-prod` （既存 Action Group） |

### 1.4 AlertRule（静的しきい値 - 比較用）

動的しきい値との比較デモ用に並置する静的アラートルール。

| フィールド | レスポンスタイム用 | CPU 用 |
|-----------|-----------------|--------|
| name | `alert-api-response-static-prod` | `alert-cpu-static-prod` |
| threshold | 3000ms（固定） | 80%（固定） |
| thresholdType | Static | Static |
| actionGroupId | `ag-library-vmss-prod` |

### 1.5 PredictiveAutoscaleSetting

バックエンド VMSS に追加する予測オートスケーリング設定。

| フィールド | 値 |
|-----------|-----|
| 対象 VMSS | `vmss-backend-prod` |
| scaleMode | `Enabled`（本番デモ時）/ `ForecastOnly`（初期確認時） |
| 最小インスタンス数 | 2 |
| 最大インスタンス数 | 4 |
| targetMetric | Percentage CPU（Average） |
| Scale-in ルール | CPU < 30% で 5 分維持時にスケールイン |

### 1.6 ChaosExperiment

障害注入実験の定義。`rg-library-vmss-prod` 内のリソースのみターゲット。

| 実験名 | 対象 | フォルト種別 | デモシナリオ |
|--------|------|------------|------------|
| `exp-backend-vm-stop` | Backend VMSS インスタンス 1 台 | VM Shutdown (Service-Direct) | US1 |
| `exp-backend-cpu-pressure` | Backend VMSS インスタンス | CPU Pressure 90% (Agent-Based) | US2 |
| `exp-db-primary-stop` | `vm-db-primary-prod` | VM Shutdown (Service-Direct) | US3 |
| `exp-api-network-delay` | Backend VMSS インスタンス | Network Delay 2000ms (Agent-Based) | US6 |

> **US8 横断デモについて**: `exp-backend-cpu-pressure` をフォールバック手段として使用する。主演は `demo-spike-load.sh` による実障 HTTP 負荷（学習データ蓄積用の `demo-warmup-load.sh` とは別スクリプト）。

### 1.7 ScheduledTask（SRE Agent スケジュールタスク）

US7 用。SRE Agent のネイティブ機能として SRE Agent ポータル上で定義する（Bicep リソースではない）。

| フィールド | 値 |
|-----------|-----|
| タスク名 | `daily-health-check-library-prod` |
| スケジュール | 毎日 08:00 JST（= 23:00 UTC） |
| 実行モード | レビューモード（初期）→ 自律モード（確認後） |
| 設定場所 | SRE Agent ポータル > 左サイドバー > スケジュールされたタスク |
| タスク手順（自然言語） | `rg-library-vmss-prod` 内の全コンポーネント（Frontend VMSS・Backend VMSS・DB VM primary/standby）の正常性を確認する。過去 24 時間以内の再起動・CPU 使用率 80% 超・エラー率 1% 超を報告し、前日平均と比較して結果を Teams チャネルに投稿する。 |

### 1.8 TeamsConnector（SRE Agent Teams コネクタ設定）

US7 用。SRE Agent のネイティブ Teams コネクタ（新規 Azure リソース不要）。

| フィールド | 値 |
|-----------|-----|
| 設定場所 | SRE Agent ポータル > Builder > Connectors > Microsoft Teams |
| 認証方式 | OAuth（Microsoft アカウントでサインイン） |
| 通知先 | 指定 Teams チャネル（運用担当チーム向け） |
| メッセージ形式 | HTML（SRE Agent が自動変換） |
| フッター | "Sent by Azure SRE Agent"（UTC タイムスタンプ・スレッドリンク付き） |
| 制約 | 1 SRE Agent インスタンスにつき Teams コネクタは 1 つのみ |

---

## 2. SRE Agent 論理エンティティ（参照・生成されるデータ）

### 2.1 Incident（インシデント）

SRE Agent が検知した障害イベント。

| フィールド | 型 | 説明 |
|-----------|----|----- |
| id | string | SRE Agent が自動生成 |
| title | string | インシデント概要（自然言語） |
| severity | enum: Critical / High / Medium / Low | 重大度 |
| status | enum: Active / Mitigated / Resolved | 状態 |
| detectedAt | datetime | 検知時刻 |
| affectedComponents | string[] | 影響コンポーネント一覧 |
| rcaSummary | string | 根本原因分析サマリー（自然言語） |
| runbookSuggestions | RunbookSuggestion[] | 推奨対応手順リスト |
| timeline | TimelineEntry[] | 対応ログ |
| resolvedAt | datetime \| null | 解消時刻 |

**状態遷移**:
```
Active → Mitigated → Resolved
         ↘ Active（再発時）
```

### 2.2 RunbookSuggestion（ランブック候補）

| フィールド | 型 | 説明 |
|-----------|----|----- |
| name | string | ランブック名（例: "Restart failed VMSS instance"） |
| autoExecutable | boolean | 自動実行可否 |
| estimatedRisk | enum: Low / Medium / High | 実行リスク |
| approvalRequired | boolean | デモ実演者の承認要否 |

### 2.3 DiagnosticResult（自然言語診断結果）

| フィールド | 型 | 説明 |
|-----------|----|----- |
| question | string | 入力された自然言語質問 |
| answer | string | SRE Agent の自然言語回答 |
| queriesExecuted | string[] | 実行された KQL クエリ |
| dataSources | string[] | 参照されたデータソース |
| answeredAt | datetime | 回答生成時刻 |

### 2.4 ScalingEvent（スケーリングイベント）

| フィールド | 型 | 説明 |
|-----------|----|----- |
| eventId | string | Azure Activity Log のイベント ID |
| triggerType | enum: Predictive / Reactive / Manual | スケーリングトリガー種別 |
| direction | enum: ScaleOut / ScaleIn | スケール方向 |
| instanceCountBefore | int | 実行前インスタンス数 |
| instanceCountAfter | int | 実行後インスタンス数 |
| executedAt | datetime | 実行時刻 |
| predictedDemand | float \| null | 予測需要値（Predictive 時のみ） |
| actualDemand | float \| null | 実績需要値 |

### 2.5 DailyHealthReport（日次ヘルスレポート）

Logic Apps が生成し Teams に送信するレポート。Log Analytics / Azure Monitor API から収集。

| フィールド | 型 | 説明 |
|-----------|----|----- |
| reportDate | date | レポート対象日付 |
| generatedAt | datetime | レポート生成時刻 |
| components | ComponentStatus[] | 各コンポーネントの健全性サマリー |
| alertCount24h | int | 直近 24 時間のアラート発報件数 |
| topAlerts | AlertSummary[] | 直近 24 時間の主要アラート（最大 5 件） |
| recommendedActions | string[] | SRE Agent の推奨フォローアップアクション |

**ComponentStatus サブタイプ**:

| フィールド | 型 | 説明 |
|-----------|----|----- |
| componentName | string | 例: `vmss-backend-prod` |
| status | enum: 🟢正常 / 🟡要確認 / 🔴障害 | ヘルスステータス |
| avgCpuPercent | float | 直近 24 時間の平均 CPU % |
| avgAvailableMemMB | float | 直近 24 時間の平均利用可能メモリ (MB) |
| heartbeatCount | int | 直近 24 時間のハートビート受信数 |

### 2.6 CrossCuttingDemoState（横断デモ状態追跞）

US8 横断デモ中に各ステップの達成を追跞する論理エンティティ（デモ確認用）。

| フィールド | 型 | 説明 |
|-----------|----|----- |
| loadInjectedAt | datetime | 高負荷注入開始時刻 |
| alertFiredAt | datetime \| null | Azure Monitor アラート発報時刻 |
| incidentCreatedAt | datetime \| null | SRE Agent インシデント起票時刻 |
| scaleOutStartedAt | datetime \| null | VMSS スケールアウト開始時刻 |
| cpuNormalizedAt | datetime \| null | CPU が正常範囲に戻った時刻 |
| incidentResolvedAt | datetime \| null | SRE Agent インシデント解消時刻 |
| totalElapsedMin | float \| null | 負荷注入から解消までの経過時間（分） |

---

## 3. デモシナリオデータ

### 3.1 DemoScenario（デモ台本）

| フィールド | 型 | 説明 |
|-----------|----|----- |
| scenarioId | string | 例: `US1-backend-stop` |
| title | string | シナリオ名称 |
| priority | enum: P1 / P2 / P3 | 優先度 |
| userStoryRef | string | 対応ユーザーストーリー番号 |
| injectionSteps | Step[] | 障害注入手順 |
| observationPoints | string[] | デモ観客への観察ポイント |
| expectedAlerts | AlertExpectation[] | 期待されるアラート発報 |
| estimatedDurationMin | int | デモ所要時間（分） |

### 3.2 AlertExpectation（期待アラート）

| フィールド | 型 | 説明 |
|-----------|----|----- |
| alertRuleName | string | 発報が期待されるアラートルール名 |
| expectedWithinMin | int | 障害注入後から発報までの最大時間（分） |
| shouldNotFire | string[] | 発報しないことを確認するアラートルール名 |
