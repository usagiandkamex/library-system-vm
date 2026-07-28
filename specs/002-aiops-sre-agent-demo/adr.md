# アーキテクチャ決定記録（ADR）— 002-aiops-sre-agent-demo

本ファイルはフィーチャー `002-aiops-sre-agent-demo`（AIOps SRE Agent デモ）に関するアーキテクチャ決定を管理する。
新規決定を追記する際は末尾に追加し、連番を振ること。

---

## 目次

| ADR | タイトル | ステータス | 日付 |
|-----|---------|-----------|------|
| [ADR-017](#adr-017) | SRE Agent を図書館システムとは別 RG（`rg-sre-shared-prod` / `eastus`）に配置 | accepted | 2026-06-11 |
| [ADR-018](#adr-018) | SRE Agent の監視対象 RG へのクロス RG RBAC に組み込みロール 4 種を採用 | accepted | 2026-06-11 |
| [ADR-019](#adr-019) | Log Analytics Workspace は既存 `law-library-prod` をそのまま参照（新設なし） | accepted | 2026-06-11 |
| [ADR-020](#adr-020) | 動的しきい値アラートはメトリクスごとに個別ルールとして設定 | accepted | 2026-06-11 |
| [ADR-021](#adr-021) | 障害注入スコープを `rg-library-prod` に限定 | accepted | 2026-06-11 |
| [ADR-022](#adr-022) | Teams 通知に SRE Agent ネイティブ Teams コネクタ（OAuth）を採用 | accepted | 2026-06-11 |
| [ADR-023](#adr-023) | 日次ヘルスチェックに SRE Agent ネイティブ Scheduled Tasks を採用（Logic Apps 不使用） | accepted | 2026-06-11 |
| [ADR-024](#adr-024) | US8 横断 E2E デモの負荷注入スクリプトを学習用（warmup）とスパイク用（spike）に分離 | accepted | 2026-06-11 |
| [ADR-025](#adr-025) | VMSS 標準オートスケーリングルール（CPU > 70% / 5 分 / +1 インスタンス）を US8 デモ用に設定 | accepted | 2026-06-11 |
| [ADR-026](#adr-026) | ChaosLinuxAgent の Ubuntu 22.04 での libssl1.1 依存問題に CustomScript + provisionAfterExtensions で対応 | accepted | 2026-06-17 |

---

## ADR-017

### SRE Agent を図書館システムとは別 RG（`rg-sre-shared-prod` / `eastus`）に配置

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-001

#### コンテキスト

フィーチャー `002-aiops-sre-agent-demo` で Azure SRE Agent を導入するにあたり、デプロイ先のリソースグループとリージョンを決定する必要があった。

既存の図書館書籍検索システムは `rg-library-prod`（Japan East）で稼働しているが、Azure SRE Agent は 2026-06-11 時点で Japan East リージョンをサポートしていない（GA リージョンは `eastus`・`westus2`・`westeurope` 等）。

また SRE Agent はデモ環境固有のリソースであり、本番インフラ（図書館システム）とライフサイクルを分けて管理することが望ましい。

#### 決定内容

**SRE Agent を専用リソースグループ `rg-sre-shared-prod`（`eastus` リージョン）に配置する。**

- 監視対象は `rg-library-prod`（Japan East）のままクロス RG / クロスリージョン監視として構成する
- SRE Agent リソースは `infra/modules/sre-agent.bicep` で定義し、`rg-sre-shared-prod` スコープでデプロイする
- デモ終了後は `az group delete --name rg-sre-shared-prod` で SRE Agent 関連リソースのみを一括削除できる

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| `rg-sre-shared-prod` / `eastus`（採用） | SRE Agent の GA リージョン。デモリソースを分離管理 | — |
| `rg-library-prod`（Japan East）に同居 | RG 管理を一元化 | Japan East で SRE Agent が利用不可（Azure サービス制限） |
| Japan East の代替リージョン（japanwest 等） | リージョン近接性 | SRE Agent の GA リージョン一覧に含まれていない |

#### 結果・影響

- SRE Agent のデプロイ・削除が既存図書館インフラに影響しない
- `rg-library-prod` の監視は Azure のクロス RG / クロスリージョン監視機能でカバーされる（ADR-018 参照）
- デプロイスクリプトは最初に `rg-sre-shared-prod` を作成してから SRE Agent をデプロイする 2 ステップ構成になる

#### 関連ドキュメント

`infra/modules/sre-agent.bicep`、`specs/002-aiops-sre-agent-demo/plan.md`

---

## ADR-018

### SRE Agent の監視対象 RG へのクロス RG RBAC に組み込みロール 4 種を採用

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-017

#### コンテキスト

ADR-017 で決定した通り、SRE Agent は `rg-sre-shared-prod`（eastus）に配置されるが、監視対象は `rg-library-prod`（Japan East）にある。SRE Agent の Managed Identity がクロス RG でリソースを参照・操作するには適切な RBAC ロール割り当てが必要。

SRE Agent が必要とする権限は大きく 3 種類: ①監視データの読み取り（ログ・メトリクス）、②リソース一覧・状態参照、③インシデント自動修復（VM/VMSS 操作）。加えて Key Vault シークレット参照（接続文字列等）が必要になる場合がある。

カスタムロールで必要最小権限を定義することも検討したが、デモ環境での管理オーバーヘッドを考慮した。

#### 決定内容

**SRE Agent マネージドアイデンティティに対して以下の組み込みロール 4 種を付与する。**

| ロール | スコープ | 付与理由 |
|-------|---------|---------|
| Monitoring Reader | `rg-library-prod`（RG） | Log Analytics / Application Insights / Azure Monitor データの読み取り |
| Reader | `rg-library-prod`（RG） | リソース一覧・設定参照（リソース健全性確認用） |
| Virtual Machine Contributor | `rg-library-prod`（RG） | VM / VMSS のインスタンス操作（インシデント自動修復） |
| Key Vault Secrets User | Key Vault スコープ（個別） | 接続文字列等のシークレット参照 |

ロール割り当ては `infra/modules/sre-agent-rbac.bicep` で管理し、`rg-library-prod` スコープで実行する。

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| 組み込みロール 4 種（採用） | Azure 標準ロール、メンテナンス不要 | — |
| Contributor（単一ロール） | 設定がシンプル | 過剰権限。書き込み・削除操作まで許可されデモ環境でのリスクが高い |
| カスタムロール（最小権限） | セキュリティ上理想的 | デモ環境向けにカスタムロール定義・管理する工数対効果が低い |
| Owner | 最上位権限 | RBAC 変更まで可能になり不適切 |

#### 結果・影響

- SRE Agent が `rg-library-prod` のリソースを参照・操作できる（監視・自動修復が有効になる）
- Virtual Machine Contributor により VMSS インスタンスの再起動・停止が自動修復フローで実行できる
- Key Vault Secrets User スコープを個別 KV に限定することで最小権限原則を維持
- `sre-agent-rbac.bicep` の再実行で RBAC 設定をべき等で適用できる

#### 関連ドキュメント

`infra/modules/sre-agent-rbac.bicep`

---

## ADR-019

### Log Analytics Workspace は既存 `law-library-prod` をそのまま参照（新設なし）

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-003、ADR-017

#### コンテキスト

SRE Agent が監視データを参照する際、Log Analytics Workspace（LAW）のリソース ID をパラメーターとして渡す必要がある。フィーチャー `002-aiops-sre-agent-demo` では SRE Agent 専用の新規 LAW を作成するか、既存の `law-library-prod` をそのまま参照するかを決定する必要があった。

`law-library-prod` は ADR-003 でフィーチャー `001-library-book-search` の一部として作成されており、Backend VMSS・DB VM・Application Insights 等のすべての監視データが集約されている。

#### 決定内容

**SRE Agent は既存の `law-library-prod`（および `appi-library-prod`）をそのまま参照する。新規 Log Analytics Workspace は作成しない。**

- `sre-agent.bicep` は `logAnalyticsWorkspaceId` と `appInsightsId` をパラメーターとして受け取り、既存リソースの ID を渡す
- デプロイ前に `az monitor log-analytics workspace show` で既存 LAW の ID を取得してスクリプトに渡す

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| 既存 `law-library-prod` を流用（採用） | リソース重複なし。既存データをそのまま活用 | — |
| SRE Agent 専用 LAW を新規作成 | データ分離が明確 | 重複コスト。既存データが SRE Agent から参照できなくなりデモ効果が低下 |
| Azure Monitor ワークスペース（新形式） | 将来の統合形式 | SRE Agent は既存 LAW を直接参照するため不要 |

#### 結果・影響

- 既存の VMSS ログ・メトリクス・Application Insights データがそのまま SRE Agent から参照可能
- 追加コストなし（既存 LAW への書き込みデータ量は変わらない）
- `rg-sre-shared-prod` 削除後も `law-library-prod` のデータは `rg-library-prod` に保持される

#### 関連ドキュメント

`infra/modules/sre-agent.bicep`

---

## ADR-020

### 動的しきい値アラートはメトリクスごとに個別ルールとして設定

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-006

#### コンテキスト

フィーチャー `002-aiops-sre-agent-demo` の US6 で、動的しきい値アラートと静的しきい値アラートの比較デモを行う。対象メトリクスは「API レスポンスタイム」と「Backend VMSS CPU 使用率」の 2 種類。

Azure Monitor のメトリクスアラートには「複数条件ルール」（1 つのルールに複数のメトリクス条件を AND/OR で組み合わせる）が存在するが、動的しきい値（DynamicThresholdCriterion）は複数条件ルールでは使用できないという制約がある。

#### 決定内容

**動的しきい値アラートは 1 ルール = 1 メトリクスとして、以下の 4 本の個別ルールを作成する。**

| ルール名 | しきい値種別 | 監視メトリクス | リソース |
|---------|------------|-------------|---------|
| `alert-api-response-dynamic-${env}` | 動的 | リクエスト応答時間 | Application Insights |
| `alert-cpu-dynamic-${env}` | 動的 | Percentage CPU | Backend VMSS |
| `alert-api-response-static-${env}` | 静的（比較用） | リクエスト応答時間 | Application Insights |
| `alert-cpu-static-${env}` | 静的（比較用） | Percentage CPU | Backend VMSS |

すべてのルールの通知先は既存の `ag-library-prod` アクショングループとする。ルール定義は `infra/modules/aiops-alert-rules.bicep` にまとめる。

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| メトリクスごとに個別ルール（採用） | Azure の技術制約に準拠 | — |
| 複数条件ルール（単一ルールで複数メトリクス） | ルール管理がシンプル | DynamicThresholdCriterion は複数条件ルールで使用不可（Azure 仕様制限） |
| Log Analytics アラート（KQL ベース） | 柔軟な条件定義が可能 | デモ目的はメトリクスアラートの動的しきい値機能の可視化のため不適合 |

#### 結果・影響

- 4 本のアラートルールを個別に管理する必要があるが、Bicep モジュールにまとめることで一括デプロイ・削除が可能
- 動的しきい値の学習データには 3 日 / 30 サンプル以上（週次パターン検出は 3 週間）が必要なため、デモ日から逆算して早期デプロイが必要

#### 関連ドキュメント

`infra/modules/aiops-alert-rules.bicep`

---

## ADR-021

### 障害注入スコープを `rg-library-prod` に限定

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-017

#### コンテキスト

フィーチャー `002-aiops-sre-agent-demo` の US1・US2・US3・US6 で Azure Chaos Studio を使って障害（VM 停止・CPU pressure・ネットワーク遅延）を注入する。Chaos Studio のターゲットとして登録できるリソースのスコープを決定する必要があった。

デモ環境では `rg-library-prod`（図書館システム本体）と `rg-sre-shared-prod`（SRE Agent）の 2 つの RG が存在する。誤って SRE Agent リソースに障害を注入すると、デモ中の監視・対応機能が失われる。

#### 決定内容

**Chaos Studio のターゲット登録・実験定義はすべて `rg-library-prod` スコープに限定する。**

- `infra/modules/chaos-studio.bicep` はすべてのターゲットとして `rg-library-prod` 内のリソースのみを指定する
- SRE Agent が配置された `rg-sre-shared-prod` は障害注入対象から完全に除外する

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| `rg-library-prod` 限定（採用） | デモの安全性を確保 | — |
| 全 RG を対象 | 柔軟な障害注入が可能 | SRE Agent への誤注入でデモが成立しなくなるリスクが高い |

#### 結果・影響

- デモ中に SRE Agent が停止するリスクがなく、クローズドループデモの安全性が確保される
- Chaos Studio Contributor ロールは `rg-library-prod` スコープのみに付与する（ADR-018 参照）

#### 関連ドキュメント

`infra/modules/chaos-studio.bicep`

---

## ADR-022

### Teams 通知に SRE Agent ネイティブ Teams コネクタ（OAuth）を採用

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-017

#### コンテキスト

フィーチャー `002-aiops-sre-agent-demo` の US7 で、SRE Agent による日次ヘルスチェック結果を Microsoft Teams チャンネルへ通知する機能が必要。

当初の設計では Logic Apps + Incoming Webhook URL によるメッセージ送信を検討していた。しかし研究フェーズで Azure SRE Agent がネイティブの Teams コネクタ（Builder > Connectors > Microsoft Teams）を内蔵していることが判明した。

#### 決定内容

**Teams 通知は SRE Agent のネイティブ Teams コネクタ（OAuth 認証）を使用する。Logic Apps および Incoming Webhook URL は使用しない。**

- SRE Agent ポータル → **Builder** → **Connectors** → **Microsoft Teams** → OAuth サインインで接続
- 通知先チャンネルは SRE Agent ポータルから GUI で選択
- 追加の Azure リソース（Logic Apps・Webhook シークレット等）は不要

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| SRE Agent ネイティブ Teams コネクタ（採用） | 追加リソース不要、OAuth 認証で安全 | — |
| Logic Apps + Incoming Webhook URL | 柔軟なメッセージフォーマット | Logic Apps の追加コスト・管理。Webhook URL をシークレット管理する必要あり |
| Power Automate フロー | M365 ライセンスで利用可 | SRE Agent との連携設定が複雑。別サービスの依存を増やしたくない |

#### 結果・影響

- 追加の Azure リソースゼロ（Logic Apps・Webhook URL シークレット等が不要）
- OAuth 認証により Webhook URL の漏洩リスクがない
- Teams コネクタの接続はポータル GUI 操作のみで完結し、Bicep による自動化は不要

#### 関連ドキュメント

`specs/002-aiops-sre-agent-demo/research.md` §6

---

## ADR-023

### 日次ヘルスチェックに SRE Agent ネイティブ Scheduled Tasks を採用（Logic Apps 不使用）

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-022

#### コンテキスト

フィーチャー `002-aiops-sre-agent-demo` の US7「日次ヘルスチェック自動実行」を実装するため、定期実行のトリガー機能が必要。

当初は Logic Apps の Recurrence トリガーを使って SRE Agent API を呼び出す構成を検討していた。しかし研究フェーズで SRE Agent が「Scheduled Tasks（スケジュールされたタスク）」機能をネイティブで持つことが確認された。

#### 決定内容

**日次ヘルスチェックは SRE Agent のネイティブ Scheduled Tasks 機能を使用する。Logic Apps は使用しない。**

- SRE Agent ポータル → **Scheduled Tasks** → **New task** で定期タスクを登録
- スケジュール: 毎日 23:00 UTC（= 翌 08:00 JST）
- 実行モード: レビューモードで開始し、動作確認後に自律モードへ切り替え可能

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| SRE Agent Scheduled Tasks（採用） | 追加リソース不要、自然言語でタスク記述 | — |
| Logic Apps Recurrence + SRE Agent API 呼び出し | 柔軟なスケジュール制御 | Logic Apps の追加コスト・管理。SRE Agent 内に完結できる機能を外部化する必要なし |
| Azure Functions タイマートリガー | コード制御が可能 | デモの趣旨（ノーコード AI 自動化）と乖離 |

#### 結果・影響

- 追加の Azure リソースゼロ（Logic Apps・Azure Functions 等が不要）
- タスク手順を自然言語で記述できるためメンテナンスコストが低い

#### 関連ドキュメント

`specs/002-aiops-sre-agent-demo/research.md` §6

---

## ADR-024

### US8 横断 E2E デモの負荷注入スクリプトを学習用（warmup）とスパイク用（spike）に分離

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-020

#### コンテキスト

フィーチャー `002-aiops-sre-agent-demo` では 2 種類の疑似トラフィックが必要:

1. **学習データ蓄積用**（US4・US6 の前提条件）: 動的しきい値アラートおよび予測オートスケーリングの学習のために、デモ日の数日〜数週間前から平常時トラフィック（RPS=10 程度）を継続して流す
2. **US8 デモ当日用スパイク**（US8 クローズドループデモ本番）: デモ当日にのみ高負荷（RPS=200 程度）を短時間注入してアラートを発報させる

当初は `PATTERN` 環境変数で切り替える単一スクリプト `demo-generate-load.sh` として設計していたが、学習用の継続実行中に誤ってスパイクモードで実行すると学習データが汚染されるリスクがあった。

#### 決定内容

**負荷スクリプトを 2 本に分離する。**

| スクリプト | 目的 | デフォルト RPS | 実行タイミング |
|-----------|------|-------------|------------|
| `scripts/demo-warmup-load.sh` | 学習データ蓄積（平常時模擬） | 10 | デモ日の数日〜数週間前から継続実行 |
| `scripts/demo-spike-load.sh` | US8 スパイク負荷注入（デモ当日専用） | 200 | US8 デモシナリオ実施時のみ |

両スクリプトは共通インターフェース（`TARGET_URL` / `DURATION_MIN` / `RPS` 環境変数）を持ち、上書き可能。

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| 2 スクリプト分離（採用） | 誤実行リスクを排除。スクリプト名で目的が明確 | — |
| 単一スクリプト + PATTERN 環境変数 | ファイル数が少ない | `PATTERN=spike` での誤実行で学習データが汚染されるリスク |

#### 結果・影響

- 学習データ蓄積の cron ジョブに `demo-warmup-load.sh` のみを登録することで、デモ当日の `demo-spike-load.sh` 誤実行リスクがゼロになる
- 各スクリプトの目的がファイル名から自明になり手順書の可読性が向上する

#### 関連ドキュメント

`scripts/demo-warmup-load.sh`、`scripts/demo-spike-load.sh`

---

## ADR-025

### VMSS 標準オートスケーリングルール（CPU > 70% / 5 分 / +1 インスタンス）を US8 デモ用に設定

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-007、ADR-024

#### コンテキスト

フィーチャー `002-aiops-sre-agent-demo` の US8「横断 E2E クローズドループ」デモでは、高負荷注入 → CPU アラート発報 → VMSS が自動スケールアウト → CPU 正常化 → SRE Agent インシデント解消、という一連の自動連携をリアルタイムで見せる必要がある。

US4 で検討した「予測オートスケーリング」は 7 日以上の学習データが必要なため、US8 MVP のタイミングでは利用できない。US8 は標準オートスケーリング（リアクティブ型）で実現する。

#### 決定内容

**US8 デモ用に以下の標準オートスケーリングルールを `vmss-backend-prod` に設定する。**

| 設定項目 | 値 | 設定理由 |
|---------|----|---------|
| スケールアウト条件 | Percentage CPU > 70% | 高負荷（RPS=200）実行時に確実に超過できるしきい値 |
| 評価期間 | 5 分 | Azure Monitor の動的しきい値アラート発報タイミングに合わせる |
| スケールアウト量 | +1 インスタンス | デモ時間内で効果が目に見える最小変化量 |
| スケールイン条件 | Percentage CPU < 30% を 10 分持続 | 負荷注入停止後に自然に元の台数に戻ることを確認するため |
| 最小インスタンス数 | 2 | 既存設定を維持 |
| 最大インスタンス数 | 6 | デモ中に上限に達してスケールアウト停止しないよう余裕を持たせる |

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| CPU > 70% / 5 分 / +1（採用） | デモ 10 分以内での発動が確実 | — |
| CPU > 80% | 既存設定の一般的なしきい値 | 高負荷でしきい値到達に時間がかかりデモ時間内（10 分）に収まらない可能性 |
| 予測オートスケーリング（US4 設定）を US8 にも使用 | 単一設定で US4・US8 両対応 | 7 日以上の学習データが必要。US8 MVP のタイミングでは利用不可 |

#### 結果・影響

- 高負荷注入から 5〜7 分以内にスケールアウトが発動し、10 分以内にクローズドループが完結できる
- スケールイン条件により、デモ後に台数が自然に元に戻ることも観客に見せられる

#### 関連ドキュメント

`infra/deploy-phase3-aiops.ps1`

---

## ADR-026

### ChaosLinuxAgent の Ubuntu 22.04 での libssl1.1 依存問題に CustomScript + provisionAfterExtensions で対応

**ステータス**: accepted | **日付**: 2026-06-17 | **関連 ADR**: ADR-021

#### コンテキスト

フィーチャー `002-aiops-sre-agent-demo` において、Chaos Studio の Agent-Based 実験（US2: CPU Pressure / US6: Network Latency）を実行するために `ChaosLinuxAgent` を `vmss-backend-prod`（Ubuntu 22.04）にインストールした。

インストール後、拡張機能が `ValidateConfiguration` フェーズで **exit code 134（SIGABRT）** でクラッシュし続けた。
調査の結果、以下の根本原因を特定した：

- `ChaosLinuxAgent 1.0.449` は .NET ベースの自己完結型実行ファイルだが、システムの `libssl` ライブラリに依存する
- Ubuntu 20.04（Focal）向けにビルドされた同バージョンは `libssl.so.1.1`（OpenSSL 1.1 系）を必要とする
- Ubuntu 22.04（Jammy）は `libssl.so.3`（OpenSSL 3.0 系）のみ提供しており、`libssl.so.1.1` が存在しない
- .NET ランタイムが `libssl.so.1.1` を見つけられずに SIGABRT でアボートする

#### 決定内容

**`libssl1.1` を Ubuntu 20.04（Focal）のアーカイブリポジトリからインストールする `CustomScript` 拡張機能を追加し、`ChaosAgent` が `provisionAfterExtensions` によってその後に実行されるよう順序制御する。**

変更内容：

| 変更対象 | 変更内容 |
|---------|----------|
| `infra/modules/chaos-studio.bicep` | `InstallLibssl11` CustomScript 拡張機能を VMSS モデルに追加 |
| `infra/modules/chaos-studio.bicep` | `ChaosAgent` に `provisionAfterExtensions: ['InstallLibssl11']` を追加 |

`CustomScript` の内容：
```bash
apt-get install -y libssl1.1 2>/dev/null || \
  (wget -q http://security.ubuntu.com/ubuntu/pool/main/o/openssl/libssl1.1_1.1.1f-1ubuntu2.23_amd64.deb \
   -O /tmp/libssl1.1.deb && dpkg -i /tmp/libssl1.1.deb)
```

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| CustomScript + provisionAfterExtensions（採用） | 既存インスタンスへの即時適用が可能、Bicep で宣言的に管理 | — |
| cloud-init に libssl1.1 追加のみ | 新規インスタンスは解消されるが既存インスタンスはリイメージが必要 | リイメージはアプリケーション設定が再初期化される |
| Ubuntu 20.04 に変更 | libssl1.1 が標準搭載 | Ubuntu 22.04 は 2027 年 4 月まで標準 LTS サポート対象。ダウングレードは不合理 |
| ChaosAgent 新バージョンの待機 | 根本解決 | バージョン 1.0.449 が最新であり代替バージョンなし |

#### 結果・影響

- `libssl1.1` インストール後、ChaosAgent の `ValidateConfiguration` が正常に完了し Chaos Studio と通信できるようになる
- `InstallLibssl11` → `ChaosAgent` の順序が保証されるため、競合状態が発生しない
- CustomScript は冪等であり再適用しても安全
- Ubuntu 22.04 への非公式パッケージ導入のため、ChaosLinuxAgent の新バージョンが OpenSSL 3.0 に対応した場合は CustomScript と `provisionAfterExtensions` を削除する

#### 関連ドキュメント

`infra/modules/chaos-studio.bicep`、`infra/scripts/backend-cloud-init.yml`、`specs/002-aiops-sre-agent-demo/research.md`
