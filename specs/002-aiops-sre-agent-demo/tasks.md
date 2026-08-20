# Tasks: AIOps / SRE Agent デモユースケース

**Feature**: 002-aiops-sre-agent-demo  
**Branch**: `002-aiops-sre-agent-demo`  
**Generated**: 2026-06-11  
**Spec**: [spec.md](spec.md) | **Plan**: [plan.md](plan.md)

**ユーザーストーリー一覧（優先度順）**:
- US8 (P1): 横断 E2E デモ（高負荷 → SRE Agent 検知 → VMSS スケールアウト → 自動解消）
- US1 (P1): SRE Agent 自動インシデント検知・対応デモ
- US2 (P2): パフォーマンス劣化 AI 診断デモ
- US6 (P2): 動的しきい値アラート異常検知デモ
- US7 (P2): 日次ヘルスチェック Teams 通知
- US3 (P3): DB フェイルオーバー監視デモ
- US4 (P3): VMSS 予測オートスケーリングデモ
- US5 (P3): 自然言語システム状態照会デモ

---

## Phase 1: Setup（デプロイオーケストレーター骨格作成）

**目的**: 全 Bicep モジュールを順番に実行するデプロイスクリプトの骨格を最初に作成し、Phase 2 以降の各ステップがすべてここに追記される形を確立する

- [X] T001 `infra/deploy-phase3-aiops.ps1` を新規作成する（パラメーター定義・エラーハンドリング・実行ステップのプレースホルダーコメントを含む骨格のみ）

---

## Phase 2: Foundational（SRE Agent コア — 全 US の前提条件）

**目的**: SRE Agent リソースと RBAC ロール割り当てを完成させる。この Phase が完了するまでいずれの US も実装・確認できない。

**⚠️ CRITICAL**: SRE Agent の RBAC 設定が完了するまでアラート・Chaos Studio の動作確認は行わない

- [X] T002 `infra/modules/sre-agent.bicep` を新規作成する（SRE Agent リソース定義：`rg-sre-shared-prod` / `eastus`、マネージドアイデンティティ有効化、`law-library-vmss-prod` / `appi-library-vmss-prod` のリソース ID を受け取るパラメーター定義、`sreAgentManagedIdentityPrincipalId` と `sreAgentResourceId` を出力）
- [X] T003 [P] `infra/modules/sre-agent-rbac.bicep` を新規作成する（`rg-library-vmss-prod` スコープで Monitoring Reader / Reader / Virtual Machine Contributor を付与、Key Vault スコープで Key Vault Secrets User を付与、`sreAgentPrincipalId` と `keyVaultName` をパラメーターとして受け取る）
- [X] T004 `infra/deploy-phase3-aiops.ps1` に SRE Agent デプロイステップを追記する（`rg-sre-shared-prod` 作成 → `sre-agent.bicep` デプロイ → プリンシパル ID 取得 → `sre-agent-rbac.bicep` を `rg-library-vmss-prod` スコープで実行）

**Checkpoint**: SRE Agent が Azure Portal から `rg-library-vmss-prod` のリソースをクエリできることを確認してから次フェーズへ

---

## Phase 3: US8 — 横断 E2E デモ: 高負荷 → 検知 → VMSS スケールアウト → 自動解消 (P1) 🎯 MVP

**ゴール**: 高負荷注入 → CPU アラート発報 → SRE Agent インシデント起票 → VMSS スケールアウト → CPU 正常化 → SRE Agent 解消 のクローズドループを 10 分以内に実証できる状態にする

**独立テスト**: `scripts/demo-spike-load.sh` を実行し、5 分以内に Azure Monitor アラート発報と SRE Agent インシデント起票を確認 → VMSS スケールアウト → CPU 正常化 → SRE Agent ミティゲートを 10 分以内に通しで確認

### US8 のテスト

- [X] T004a [P] [US8] `tests/e2e/us8-closed-loop-test.md` を作成する（`demo-spike-load.sh` 実行 → Azure Monitor アラート発報（5 分以内）→ SRE Agent インシデント起票 → VMSS スケールアウト発動 → CPU 正常化 → SRE Agent ミティゲートが 10 分以内に完了することを確認するチェックリスト形式のテスト手順書。各ステップの期待タイムスタンプ・確認 URL・スクリーンショット取得箇所を含む）

### US8 の実装

- [X] T005 [US8] `infra/modules/aiops-alert-rules.bicep` を新規作成する（動的しきい値アラート 2 本：`alert-api-response-dynamic-prod` / `alert-cpu-dynamic-prod`、静的しきい値アラート 2 本：`alert-api-response-static-prod` / `alert-cpu-static-prod`、すべての通知先に `ag-library-vmss-prod` を指定、`appInsightsId` / `backendVmssId` / `actionGroupId` をパラメーターとして受け取る）
- [X] T006 [P] [US8] `infra/deploy-phase3-aiops.ps1` に VMSS 標準オートスケーリングルール設定ステップを追記する（`az monitor autoscale create` / `az monitor autoscale rule create` コマンドで `vmss-backend-prod` に CPU > 70% を 5 分持続で +1 インスタンスのルールを設定）
- [X] T007 [P] [US8] `scripts/demo-spike-load.sh` を新規作成する（`TARGET_URL` / `DURATION_MIN` / `RPS` 環境変数を受け取り、デフォルト RPS=200 で `curl` ループまたは `k6` を実行。スクリプト完了時にリクエスト数・エラー率のサマリーを出力）
- [X] T008 [US8] `infra/deploy-phase3-aiops.ps1` にアラートルールデプロイステップを追記する（`aiops-alert-rules.bicep` を `rg-library-vmss-prod` にデプロイ）
- [ ] T009 [US8] US8 クローズドループを通しで検証する（`demo-spike-load.sh` 実行 → Azure Monitor アラート発報 → SRE Agent インシデント起票 → VMSS スケールアウト実行 → CPU 正常化 → SRE Agent ミティゲートが 10 分以内に完了することを確認し、所要時間を `quickstart.md` のトラブルシューティング表に記録）

**Checkpoint**: US8 クローズドループが 10 分以内に完結することを確認。この時点で **MVP デモ実施可能**

---

## Phase 4: US1 — SRE Agent 自動インシデント検知・対応デモ (P1)

**ゴール**: バックエンド VM 停止障害を Chaos Studio で注入し、SRE Agent が 5 分以内にインシデントを起票して RCA と推奨ランブックを提示できる状態にする

**独立テスト**: `demo-inject-fault.ps1 -Scenario us1-backend-stop` 実行後、5 分以内に SRE Agent インシデント起票・RCA 表示・推奨ランブック提示を確認

### US1 のテスト

- [X] T009a [P] [US1] `tests/e2e/us1-incident-detection-test.md` を作成する（`demo-inject-fault.ps1 -Scenario us1-backend-stop` 実行 → 5 分以内の SRE Agent インシデント起票 → RCA サマリー表示 → 推奨ランブック提示 → 承認後自動修復の確認チェックリスト。インシデントタイムライン画面のスクリーンショット取得手順を含む）

### US1 の実装

- [X] T010 [US1] `infra/modules/chaos-studio.bicep` を新規作成する（Service-Direct ターゲット登録：`vmss-backend-prod` インスタンス VM 停止実験 `exp-backend-vm-stop` を定義、スコープは `rg-library-vmss-prod` に限定、`backendVmssName` / `dbPrimaryVmName` / `enableAgentBasedFaults` をパラメーターとして受け取る）
- [X] T011 [P] [US1] `scripts/demo-inject-fault.ps1` を新規作成する（`-Scenario us1-backend-stop` に対応、Chaos Studio API 呼び出しまたは `az vm stop` で 1 インスタンスを停止、実行前に確認プロンプト表示、`-DryRun` スイッチで操作内容のみ表示）
- [X] T012 [US1] `infra/deploy-phase3-aiops.ps1` に Chaos Studio デプロイステップを追記する（`chaos-studio.bicep` を `rg-library-vmss-prod` にデプロイ）
- [X] T013 [US1] US1 シナリオを通しで検証する（`demo-inject-fault.ps1 -Scenario us1-backend-stop` 実行 → SRE Agent インシデント起票・RCA サマリー・推奨ランブック表示を 5 分以内に確認、インシデントタイムライン画面をキャプチャして `quickstart.md` に反映）

**Checkpoint**: US1 シナリオが単独で再現可能

---

## Phase 5: US2 — パフォーマンス劣化 AI 診断デモ (P2)

**ゴール**: Chaos Studio CPU pressure で API レスポンス劣化を発生させ、SRE Agent または Application Insights Smart Detection がボトルネックを特定できる状態にする

**独立テスト**: `demo-inject-fault.ps1 -Scenario us2-cpu-pressure` 実行後、パフォーマンスアラート発報と SRE Agent による劣化箇所特定を確認

### US2 のテスト

- [X] T013a [P] [US2] `tests/e2e/us2-performance-diagnosis-test.md` を作成する（`demo-inject-fault.ps1 -Scenario us2-cpu-pressure` 実行 → Application Insights パフォーマンスアラート発報 → SRE Agent による劣化箇所特定（CPU リソース枯渇 / スレッドプール枯渇等）→ 推奨対応策提示の確認チェックリスト。Application Insights 画面のグラフ確認手順を含む）

### US2 の実装

- [X] T014 [US2] `infra/modules/chaos-studio.bicep` を更新する（Agent-Based Faults 対応：`exp-backend-cpu-pressure` 実験を追加、`enableAgentBasedFaults=true` パラメーター時に Chaos Agent 拡張機能のインストール設定を含む）
- [X] T015 [P] [US2] `scripts/demo-inject-fault.ps1` に `us2-cpu-pressure` シナリオを追加する（Chaos Studio Agent-Based CPU pressure 実験を起動する処理）
- [ ] T016 [US2] US2 シナリオを通しで検証する（CPU pressure 注入 → Application Insights パフォーマンスアラート発報 → SRE Agent による劣化原因特定（DB 接続 / スレッド枯渇 等）を確認）

**Checkpoint**: US2 シナリオが単独で再現可能

---

## Phase 6: US6 — 動的しきい値アラート異常検知デモ (P2)

**ゴール**: ネットワーク遅延を注入して「動的しきい値のみ発報・静的は発報しない」状況を実証できる状態にする

**独立テスト**: `demo-inject-fault.ps1 -Scenario us6-network-delay` 実行後、`alert-api-response-dynamic-prod` が発報し `alert-api-response-static-prod` は発報しないことを Azure Portal で確認

### US6 のテスト

- [X] T016a [P] [US6] `tests/e2e/us6-dynamic-alert-test.md` を作成する（`demo-inject-fault.ps1 -Scenario us6-network-delay` 実行 → `alert-api-response-dynamic-prod` 発報 / `alert-api-response-static-prod` 未発報の確認 → Azure Portal グラフで動的しきい値の青い許容帯域が表示されることの確認チェックリスト。静的アラートと動的アラートの比較画面スクリーンショット手順を含む）

### US6 の実装

> **NOTE**: `aiops-alert-rules.bicep` は Phase 3 (T005) で作成済みのため動的/静的アラートルールは利用可能。US6 では Chaos Studio 実験追加とスクリプト拡張のみ行う。

- [X] T017 [US6] `infra/modules/chaos-studio.bicep` を更新する（`exp-api-network-delay` 実験を追加：Agent-Based Network Delay 2000ms、バックエンド VMSS インスタンスを対象）
- [X] T018 [P] [US6] `scripts/demo-inject-fault.ps1` に `us6-network-delay` シナリオを追加する（Chaos Studio Agent-Based Network Delay 実験を起動する処理）
- [ ] T019 [US6] US6 静的 vs 動的アラート比較を通しで検証する（遅延注入 → `alert-api-response-dynamic-prod` 発報 / `alert-api-response-static-prod` 未発報を確認、Azure Portal のグラフで許容帯域（青い網掛け）と測定値折れ線が表示されることを確認）

**Checkpoint**: US6 シナリオが単独で再現可能

---

## Phase 7: US7 — 日次ヘルスチェック Teams 通知 (P2)

**ゴール**: SRE Agent が毎朝 08:00 JST に図書館システム全コンポーネントの稼働状況を Teams チャンネルへ自動投稿できる状態にする

**独立テスト**: Scheduled Task を手動で即時実行し、Teams チャンネルに全コンポーネントステータス・アラート件数・主要メトリクスを含むレポートが投稿されることを確認

### US7 のテスト

- [X] T019a [P] [US7] `tests/e2e/us7-teams-notification-test.md` を作成する（SRE Agent → Scheduled Tasks → Run now 実行 → Teams チャンネルへの投稿確認チェックリスト。確認必須項目: 全コンポーネント稼働状態 / 直近 24 時間アラート件数 / CPU 使用率前日比較 / エラー率前日比較 / 推奨アクション / "Sent by Azure SRE Agent" フッターの 6 項目を網羅）

### US7 の実装（ポータル手動設定 — Bicep 不要）

- [ ] T020 [US7] SRE Agent ポータルで Teams コネクタを接続する（Builder > Connectors > Microsoft Teams > Connect → 担当チームアカウントで OAuth サインイン → 通知先チャンネル `図書館システム運用` を選択して保存）
- [ ] T021 [US7] SRE Agent ポータルで Scheduled Task `daily-health-check-library-prod` を登録する（スケジュール: 毎日 23:00 UTC / 実行モード: レビューモード / タスク手順: `rg-library-vmss-prod` 内全コンポーネントのヘルス確認・前日比較・Teams 投稿）
- [ ] T022 [US7] Scheduled Task を手動で即時実行し Teams チャンネルへの投稿を確認する（全コンポーネントステータス / 直近 24 時間アラート件数 / CPU 平均 / API レスポンスタイム / 推奨アクションが含まれることを確認）

**Checkpoint**: US7 日次 Teams 通知が定刻に自動実行されることを確認

---

## Phase 8: US3 — DB フェイルオーバー監視デモ (P3)

**ゴール**: DB プライマリ VM 停止 → pg_auto_failover によるスタンバイへの切り替え → SRE Agent がフェイルオーバーイベントを記録し書籍検索継続稼働を確認できる状態にする

**独立テスト**: `demo-inject-fault.ps1 -Scenario us3-db-stop` 実行後、SRE Agent インシデント起票 + フェイルオーバー完了後も書籍検索 API が正常に応答することを確認

### US3 のテスト

- [X] T022a [P] [US3] `tests/e2e/us3-db-failover-test.md` を作成する（`demo-inject-fault.ps1 -Scenario us3-db-stop` 実行 → SRE Agent インシデント起票 → pg_auto_failover 完了確認 → フェイルオーバー中および完了後も書籍検索 API が正常応答することの確認チェックリスト。`psql -h <standby-ip> -c "SELECT pg_is_in_recovery();"` による切り替え確認コマンドを含む）

### US3 の実装

- [X] T023 [US3] `infra/modules/chaos-studio.bicep` を更新する（`exp-db-primary-stop` 実験を追加：Service-Direct VM Shutdown、`vm-db-primary-prod` を対象）
- [X] T024 [P] [US3] `scripts/demo-inject-fault.ps1` に `us3-db-stop` シナリオを追加する（`vm-db-primary-prod` を Chaos Studio Service-Direct または `az vm stop` で停止する処理）
- [ ] T025 [US3] US3 シナリオを通しで検証する（DB プライマリ停止 → SRE Agent インシデント起票 → pg_auto_failover 完了確認 → 書籍検索 API 継続稼働確認 → SRE Agent タイムライン上でフェイルオーバーイベント記録を確認）

**Checkpoint**: US3 シナリオが単独で再現可能

---

## Phase 9: US4 — VMSS 予測オートスケーリングデモ (P3)

**ゴール**: `demo-warmup-load.sh` で 7 日以上のメトリクスを蓄積した後、予測スケーリング（`ForecastOnly` → `Enabled`）が負荷増加より少なくとも 5 分前にスケールアウトすることを確認できる状態にする

**独立テスト**: Azure Portal のスケーリング履歴に「予測に基づくスケールアウト」イベントが記録されることを確認。予測需要グラフと実際のリクエスト数グラフを 1 画面に表示できることを確認

### US4 のテスト

- [X] T025a [P] [US4] `tests/e2e/us4-predictive-autoscale-test.md` を作成する（7 日以上のデータ蓄積後に Azure Portal → `vmss-backend-prod` → スケーリングで「予測に基づくスケールアウト」イベントが履歴に表示されること / 予測需要グラフと実績グラフが同一画面で確認できることの確認チェックリスト。`ForecastOnly` / `Enabled` 各モードでのグラフ表示差異のスクリーンショット取得手順を含む）

### US4 の実装

- [X] T026 [US4] `infra/modules/predictive-autoscale.bicep` を新規作成する（Backend VMSS 予測オートスケーリング設定：`scaleMode` / `minInstances` / `maxInstances` パラメーター対応、初期デプロイは `ForecastOnly` モードを想定）
- [X] T027 [P] [US4] `scripts/demo-warmup-load.sh` を新規作成する（`TARGET_URL` / `DURATION_MIN` / `RPS` 環境変数を受け取り、デフォルト RPS=10 で平常時トラフィックを継続生成。学習データ蔓積目的。定期実行を容易にするため cron 設定例をスクリプト内コメントに記載）
- [X] T028 [US4] `infra/deploy-phase3-aiops.ps1` に `predictive-autoscale.bicep` デプロイステップを追記する（`scaleMode=ForecastOnly` で初期デプロイ）
- [X] T029 [US4] `ForecastOnly` モードでデプロイし `demo-warmup-load.sh` による学習データ蓄積を開始する（7 日以上の継続実行が必要。デモ予定日から逆算して早期に開始すること）
- [ ] T030 [US4] 7 日以上データ蓄積後: `predictive-autoscale.bicep` を `scaleMode=Enabled` で再デプロイし US4 シナリオを通しで検証する（スケーリング履歴に「予測に基づくスケールアウト」イベントを確認、予測需要グラフと実績グラフを `quickstart.md` に反映）

**Checkpoint**: US4 予測スケーリンググラフをデモ観客に提示できる状態

---

## Phase 10: US5 — 自然言語システム状態照会デモ (P3)

**ゴール**: SRE Agent のチャットインターフェースで自然言語質問に対し Log Analytics クエリを自動生成・実行して 30 秒以内に回答できることを確認する

**独立テスト**: 「過去 1 時間で最もエラーが多かったコンポーネントは？」と質問し、SRE Agent が `rg-library-vmss-prod` の Log Analytics データを参照して正確な回答を 30 秒以内に返すことを確認

### US5 のテスト

- [X] T030a [P] [US5] `tests/e2e/us5-natural-language-test.md` を作成する（SRE Agent チャットで 5 問の質問を順番に実行し、各質問の回答時間・回答精度・Log Analytics データ参照有無を記録するテスト手順書。期待回答例（`rg-library-vmss-prod` のリソース名・メトリクス値を含む具体的な回答）と合否判定基準（30 秒以内 / Log Analytics データ参照あり）を含む）

### US5 の実装

- [ ] T031 [US5] SRE Agent チャットインターフェースで `rg-library-vmss-prod` の Log Analytics クエリが正常に実行されることを確認する（quickstart.md の 5 サンプル質問を順に実行し、応答時間と回答精度を記録）
- [X] T032 [P] [US5] `specs/002-aiops-sre-agent-demo/quickstart.md` の US5 デモ手順セクションに 5 問の質問スクリプトと期待回答例を追記する

**Checkpoint**: US5 自然言語照会が 30 秒以内に回答を返すことを確認

---

## Final Phase: ポリッシュ・横断確認

- [X] T033 [P] `infra/deploy-phase3-aiops.ps1` を dry run / `-WhatIf` モードで全ステップ通し実行し、エラーがないことを確認する
- [X] T034 [P] `infra/modules/chaos-studio.bicep` に全実験（`exp-backend-vm-stop` / `exp-backend-cpu-pressure` / `exp-api-network-delay` / `exp-db-primary-stop`）が定義されていることを最終確認する
- [ ] T035 `specs/002-aiops-sre-agent-demo/quickstart.md` の全シナリオ（US8・US1・US2・US6・US7・US3・US4・US5）を通しでリハーサルし、実測タイミングとトラブルシューティング注記を更新する

---

## 依存関係グラフ

```
Phase 1 (Setup)
  └── Phase 2 (Foundational: SRE Agent + RBAC)
        ├── Phase 3 (US8) 🎯 ← MVP
        ├── Phase 4 (US1)
        │     ├── Phase 5 (US2)  chaos-studio.bicep 拡張
        │     ├── Phase 6 (US6)  chaos-studio.bicep 拡張 / aiops-alert-rules 利用
        │     └── Phase 8 (US3)  chaos-studio.bicep 拡張
        ├── Phase 7 (US7)        ポータル設定のみ / 他 US と非依存
        ├── Phase 9 (US4)        7 日以上のデータ蓄積が必要 → 早期着手
        └── Phase 10 (US5)       Log Analytics 確認のみ
Phase 3〜10 完了後 → Final Phase
```

## 並列実行の例

| Phase | 並列実行可能なタスク |
|-------|----------------|
| Phase 2 | T003 と T002 は並列可 |
| Phase 3 | T004a（テスト）/ T006・T007 は T005 完了後に並列可 |
| Phase 4 | T009a（テスト）/ T011 は T010 と並列可 |
| Phase 5 | T013a（テスト）/ T015 は T014 と並列可 |
| Phase 6 | T016a（テスト）/ T018 は T017 と並列可 |
| Phase 7 | T019a（テスト）/ T021 は T020 と並列可 |
| Phase 8 | T022a（テスト）/ T024 は T023 と並列可 |
| Phase 9 | T025a（テスト）/ T027 は T026 と並列可 |
| Phase 10 | T030a（テスト）/ T032 は T031 と並列可 |
| Final  | T033・T034 は並列可 |

## 実装戦略

**MVP スコープ（Phase 1〜3）**: Phase 3 完了時点で US8 クローズドループデモが単独実施可能。最小工数で最大の AIOps デモ価値を提供できる。

**インクリメンタル拡張**: Phase 4（US1）以降は独立して追加できる。デモ日程が決まっている場合は P1 → P2 → P3 の順に優先する。

**Portal 設定（US7）**: Phase 7 は Bicep 不要のポータル操作のみ。Phase 2 完了後であれば他の Phase と並行して実施可能。

**長期タスク（US4）**: T029 は 7 日以上の運用を必要とする。デモ予定日から逆算して **最優先で開始** すること。
