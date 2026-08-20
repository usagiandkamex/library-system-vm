# Implementation Plan: AIOps / SRE Agent デモユースケース

**Branch**: `main` | **Date**: 2026-06-11 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/002-aiops-sre-agent-demo/spec.md`

## Summary

サンプル市図書館書籍検索システム（既存・Azure Japan East）をデモターゲットとして、Azure SRE Agent による自律的監視・インシデント対応・予測スケーリング・動的しきい値アラートの一連の AIOps ユースケースをデモンストレーション可能な環境を整備する。新規インフラは SRE Agent 専用 RG（`rg-sre-shared-prod` / `eastus`）と、既存 `rg-library-vmss-prod` への追加アラートルール・Chaos Studio・VMSS 予測スケーリング設定で構成する。

## Technical Context

**Language/Version**: PowerShell 7 / Azure CLI 2.60+（インフラ操作スクリプト）、Bash（疑似負荷スクリプト）

**Primary Dependencies**:
- Azure SRE Agent（GA、英語インターフェース）
- Azure Monitor（動的しきい値アラート / 予測オートスケーリング）
- Azure Chaos Studio（GA、障害注入）
- 既存: Azure Bicep、Log Analytics Workspace (`law-library-vmss-prod`)、Application Insights (`appi-library-vmss-prod`)、Action Group (`ag-library-vmss-prod`)

**Storage**: 新規データストアなし。メトリクス・ログはすべて既存 Log Analytics Workspace / Application Insights に格納。

**Testing**: デモシナリオ手順書によるシナリオテスト（自動テストなし）。各シナリオの期待アラート発報を手動確認。

**Target Platform**:
- SRE Agent リソース: `eastus`（Japan East 非対応のため）
- 監視対象・追加アラートルール: `rg-library-vmss-prod`（Japan East）
- クロスリージョン監視: サポート対象

**Project Type**: Infrastructure / デモ環境整備（アプリケーションコード変更なし）

**Performance Goals**:
- VM 停止 → SRE Agent アラート発報: 5 分以内（SC-001）
- 自然言語質問 → 回答: 30 秒以内（SC-004）
- 全デモシナリオ完結: 15 分以内（SC-006）

**Constraints**:
- SRE Agent は英語インターフェースのみ
- 動的しきい値は 3 日 / 30 サンプル以上の学習データが必要
- 予測オートスケーリングは 7 日以上のデータが必要（Percentage CPU のみ対応）
- 動的しきい値アラートは複数条件ルールでは使用不可（メトリクスごとに個別ルール）
- 障害注入スコープは `rg-library-vmss-prod` に限定

**Scale/Scope**: 既存 10 ユーザー環境へのデモ機能追加。新規 VM・VMSS は作成しない。

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

Library System VM コンスティテューション準拠確認（`.specify/memory/constitution.md` 参照）：

- [x] **原則 I（仕様駆動開発）**: spec.md が存在し、NEEDS CLARIFICATION ゼロで計画フェーズへ移行
- [x] **原則 II（ウォーターフォール）**: 仕様フェーズ完了後に計画フェーズへ移行している
- [x] **原則 III（ドキュメント整合性）**: plan.md の内容は spec.md の要件・アーキテクチャ決定事項と整合している
- [x] **原則 IV（自主レビュー）**: 設計フェーズ完了後に spec.md との整合性を確認済み（下記参照）
- [x] **原則 V（品質ゲート）**: 必須成果物（research.md, data-model.md, contracts/, quickstart.md）が揃った

### 自主レビュー記録（設計後）

| 確認項目 | 結果 |
|---------|------|
| FR-001〜FR-017 すべてに対応する設計要素が存在するか | ✅ |
| SRE Agent の Japan East 非対応を設計に反映しているか | ✅ `eastus` リージョン指定 |
| クロス RG 監視（`rg-sre-shared-prod` → `rg-library-vmss-prod`）の RBAC 設計があるか | ✅ data-model.md RbacAssignment / contracts/infra.md `sre-agent-rbac.bicep` |
| 動的しきい値の学習データ要件をデモ準備手順に反映しているか | ✅ quickstart.md フェーズ 2 |
| 予測オートスケーリングの段階的有効化（ForecastOnly → Enabled）が手順化されているか | ✅ quickstart.md フェーズ 3 |
| US7 の日次ヘルスチェックが SRE Agent ネイティブ機能（Scheduled Tasks + Teams コネクタ）で実現化されているか | ✅ Logic Apps 不要、追加 Azure リソースゼロ |
| 障害注入スコープが `rg-library-vmss-prod` に限定されているか | ✅ contracts/infra.md `demo-inject-fault.ps1` の安全制約 |
| 固有の Azure サブスクリプション ID が設計ドキュメントに含まれていないか | ✅ |

## Project Structure

### Documentation (this feature)

```text
specs/002-aiops-sre-agent-demo/
├── spec.md              # 機能仕様書
├── plan.md              # 本ファイル (/speckit.plan コマンド出力)
├── research.md          # Phase 0: Azure SRE Agent / Chaos Studio / 動的しきい値 調査結果
├── data-model.md        # Phase 1: インフラエンティティ・SRE Agent 論理エンティティ定義
├── quickstart.md        # Phase 1: デプロイ・デモ実施手順
├── contracts/
│   └── infra.md         # Phase 1: Bicep モジュール・スクリプト契約仕様
└── tasks.md             # Phase 2 以降（/speckit.tasks で生成）
```

### Source Code (repository root)

既存アプリケーションコード（`backend/`・`frontend/`・`db/`）の変更なし。  
追加するのはインフラ IaC とデモスクリプトのみ。

```text
infra/
├── deploy-phase3-aiops.ps1          # AIOps デモ環境デプロイスクリプト（新規）
└── modules/
    ├── sre-agent.bicep              # SRE Agent リソース（新規）
    ├── sre-agent-rbac.bicep         # クロス RG RBAC ロール割り当て（新規）
    ├── aiops-alert-rules.bicep      # 動的・静的しきい値アラートルール（新規）
    ├── predictive-autoscale.bicep   # VMSS 予測オートスケーリング設定（新規）
    └── chaos-studio.bicep           # Chaos Studio ターゲット・実験（新規）

scripts/
├── demo-inject-fault.ps1            # デモ障害注入スクリプト（新規）
├── demo-warmup-load.sh              # 平常時模擬負荷（学習データ蓄積用）（新規）
└── demo-spike-load.sh               # US8 横断E2Eデモ用スパイク負荷（新規）
```

**Structure Decision**: インフラ IaC は既存 `infra/modules/` 配下にモジュール単位で追加。デモ用スクリプトは既存 `scripts/` 配下に追加。新規サービス・アプリは作成しない。

## デモシナリオとシステムコンポーネント対応

| シナリオ | ユーザーストーリー | 使用コンポーネント | 所要時間 |
|---------|----------------|-----------------|---------|
| **[メイン] 横断 E2E: 高負荷 → 検知 → スケール → 解消** | **US8 (P1)** | **SRE Agent + Azure Monitor + VMSS 標準オートスケール + demo-spike-load.sh** | **10 分** |
| SRE Agent 自動インシデント対応 | US1 (P1) | SRE Agent + Chaos Studio (`exp-backend-vm-stop`) | 5 分 |
| パフォーマンス劣化診断 | US2 (P2) | SRE Agent + Application Insights + Chaos Studio (`exp-backend-cpu-pressure`) | 5 分 |
| DB フェイルオーバー監視 | US3 (P3) | SRE Agent + pg_auto_failover + Chaos Studio (`exp-db-primary-stop`) | 5 分 |
| VMSS 予測スケーリング | US4 (P3) | Azure Monitor 予測オートスケーリング | 事前設定後グラフ提示 |
| 自然言語システム照会 | US5 (P3) | SRE Agent チャット + Log Analytics | 3 分 |
| 動的しきい値比較 | US6 (P2) | Azure Monitor 動的/静的アラート + Chaos Studio (`exp-api-network-delay`) | 3 分 |
| 日次ヘルスチェック Teams 送信 | US7 (P2) | SRE Agent Scheduled Tasks + Teams コネクタ | 事前設定後毎日自動実行 |

## 実装フェーズ概要

### Phase A: インフラ IaC（Bicep モジュール作成）
1. `sre-agent.bicep` — SRE Agent リソース定義（`rg-sre-shared-prod` / `eastus`）
2. `sre-agent-rbac.bicep` — クロス RG RBAC ロール割り当て
3. `aiops-alert-rules.bicep` — 動的/静的しきい値アラートルール 4 本
4. `predictive-autoscale.bicep` — VMSS 予測スケーリング設定更新
5. `chaos-studio.bicep` — Chaos Studio ターゲット・実験定義
6. `deploy-phase3-aiops.ps1` — 上記を順番にデプロイするスクリプト

### Phase B: デモスクリプト作成
7. `scripts/demo-inject-fault.ps1` — 障害注入（us1/us2/us3/us6 の 4 シナリオ対応）
8. `scripts/demo-warmup-load.sh` — 平常時模擬負荷（学習データ蓄積用）
9. `scripts/demo-spike-load.sh` — US8 横断 E2E デモ用スパイク負荷（デモ当日のみ実行）

### Phase C: デモ前準備
9. 疑似負荷でメトリクスを 7 日以上蓄積
10. 動的しきい値アラートの学習完了確認
11. 予測スケーリングを `ForecastOnly` で確認後 `Enabled` に切り替え
12. **US7 設定**: SRE Agent ポータルで Teams コネクタ（OAuth）を接続し、日次ヘルスチェック Scheduled Task を登録（Bicep 不要）
13. 全シナリオの事前リハーサル実施

## 既存インフラとの依存関係

| 既存リソース | 用途 | 変更の有無 |
|------------|------|-----------|
| `law-library-vmss-prod` | SRE Agent のクエリ対象（A案: そのまま参照） | なし |
| `appi-library-vmss-prod` | API メトリクス取得元、動的しきい値アラート対象 | なし |
| `ag-library-vmss-prod` | 追加アラートルールの通知先 Action Group | なし |
| `alert-vm-heartbeat-prod` | 既存ハートビートアラート（US1 デモで活用） | なし |
| `vmss-backend-prod` | 予測オートスケーリング・Chaos Studio 対象 | スケーリング設定追加 |
| `vm-db-primary-prod` | US3 Chaos Studio 対象 | Chaos Studio ターゲット登録のみ |
