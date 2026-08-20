# クイックスタート: AIOps / SRE Agent デモユースケース

**対象フィーチャー**: 002-aiops-sre-agent-demo  
**作成日**: 2026-06-11

---

## 前提条件

- 図書館書籍検索システム（`001-library-book-search`）が Azure に正常デプロイ済みであること
  - デプロイ手順: [deploy-guide.md](../../deploy-guide.md) 参照
  - 既存リソースグループ: `rg-library-vmss-prod`
- Azure CLI にログイン済みで、対象サブスクリプションが選択されていること
- Bicep CLI がインストール済みであること（`az bicep install` で導入）

---

## フェーズ 1: AIOps デモ環境のデプロイ

### 1-1. 共有 RG の作成（SRE Agent 用）

```powershell
# SRE Agent は Japan East 非対応のため米国リージョンを使用する
$sreLocation = "eastus"
$sreRg = "rg-sre-shared-prod"

az group create --name $sreRg --location $sreLocation
```

### 1-2. AIOps デモ環境のデプロイ

```powershell
cd infra

az deployment sub create `
  --location japaneast `
  --template-file deploy-phase3-aiops.ps1 `
  --parameters env=prod
```

> **Note**: `deploy-phase3-aiops.ps1` は以下を順番に実行する。  
> 1. SRE Agent デプロイ（`rg-sre-shared-prod`）  
> 2. RBAC ロール割り当て（`rg-library-vmss-prod` スコープ）  
> 3. 動的・静的しきい値アラートルール作成  
> 4. VMSS 予測オートスケーリング設定（`ForecastOnly` モード）  
> 5. Chaos Studio Service-Direct ターゲット登録

---

## フェーズ 2: デモ前の学習データ蓄積

動的しきい値アラートと予測オートスケーリングは学習データが必要なため、事前に疑似トラフィックを流す。

```bash
# バックエンド API の URL を設定
export TARGET_URL="https://<AGW-パブリックIP>/api"
export DURATION_MIN=120   # 2 時間分の平常トラフィック
export RPS=10

bash scripts/demo-warmup-load.sh
```

> 学習データ蓄積専用スクリプト。デモ当日の US8 スパイク注入（`demo-spike-load.sh`）とは別プロセスで実行する。

**最小蓄積期間の目安**:

| 機能 | 最小期間 | 推奨期間 |
|------|---------|---------|
| 動的しきい値（基本） | 3 日 / 30 サンプル | 3 週間（週次パターン検出） |
| 予測オートスケーリング | 7 日 | 15 日（最大精度） |

---

## フェーズ 3: 予測オートスケーリングの切り替え

7 日以上データが蓄積されたら、`ForecastOnly` から `Enabled` に切り替える。

```powershell
az deployment group create `
  --resource-group rg-library-vmss-prod `
  --template-file infra/modules/predictive-autoscale.bicep `
  --parameters backendVmssName=vmss-backend-prod `
               env=prod `
               scaleMode=Enabled `
               minInstances=2 `
               maxInstances=4
```

---

## フェーズ 4: US7 — Teams コネクタと日次ヘルスチェックタスクの設定

SRE Agent のネイティブ機能で完結するため、追加の Azure リソースデプロイは不要。

### 4-1. Teams コネクタを接続する

1. SRE Agent ポータルを開く（Azure Portal > SRE Agent リソース > ポータルを開く）
2. 左サイドバー > **Builder** > **Connectors** を選択
3. **Microsoft Teams** の「Connect」をクリック
4. Microsoft アカウント（デモ用 Teams チャネルへの投稿権限を持つアカウント）で OAuth サインイン
5. 通知先チャネル（例: `図書館システム運用`）を選択して保存

### 4-2. 日次ヘルスチェックタスクを登録する

1. 左サイドバー > **スケジュールされたタスク** > **新規作成** をクリック
2. 以下を入力:

| 項目 | 値 |
|------|-----|
| タスク名 | `daily-health-check-library-prod` |
| スケジュール | 毎日 / 23:00 UTC（= 翌 08:00 JST） |
| 実行モード | レビューモード（確認後に自律モードへ切り替え可） |

3. タスク手順（自然言語）に以下を入力:

```
rg-library-vmss-prod 内の全コンポーネント（フロントエンド VMSS・バックエンド VMSS・DB VM primary/standby）の
正常性を確認する。過去 24 時間以内の再起動、CPU 使用率が 80% を超えたコンポーネント、または
エラー率が 1% を超えたサービスを報告する。現在のエラー率を前日平均と比較し、結果を Teams チャネルに投稿する。
```

4. 「保存」をクリックしてタスクを有効化
5. タスク一覧で「次の実行」が翌 23:00 UTC になっていることを確認

### 4-3. 動作確認（デモ当日前日）

次の定刻実行後、Teams チャネルに以下が含まれるメッセージが届いていることを確認:

- 全コンポーネントの稼働状態（🟢正常 / 🟡要確認 / 🔴障害）
- 直近 24 時間のアラート発報件数
- CPU・エラー率の前日比較
- 推奨フォローアップアクション（異常がある場合）
- フッター: "Sent by Azure SRE Agent"（タイムスタンプ・スレッドリンク付き）

---

## デモ実施手順

### シナリオ US1: SRE Agent 自動インシデント検知・対応

```powershell
# バックエンド VM 1 台を停止して障害を注入
.\scripts\demo-inject-fault.ps1 -Scenario us1-backend-stop

# SRE Agent ダッシュボードで以下を確認:
# 1. 5 分以内にインシデント起票
# 2. RCA サマリーの自然言語表示
# 3. 推奨ランブック（VMSS 修復）の提示
# 4. 承認後の自動修復実行
```

### シナリオ US2: パフォーマンス劣化の AI 診断

```powershell
# CPU 高負荷を注入してパフォーマンス劣化を発生させる
.\scripts\demo-inject-fault.ps1 -Scenario us2-cpu-pressure
```

Application Insights の「調査」→「パフォーマンス」でボトルネックを確認。

### シナリオ US3: DB フェイルオーバー監視

```powershell
# DB プライマリ VM を停止
.\scripts\demo-inject-fault.ps1 -Scenario us3-db-stop

# SRE Agent タイムラインで確認:
# - DB ハートビート断絶の検知
# - pg_auto_failover によるフェイルオーバー完了イベント
# - 書籍検索サービスの継続稼働確認
```

### シナリオ US5: 自然言語でシステム状態照会

SRE Agent のチャットインターフェース（**Ask** または **Chat** 機能）で以下の 5 問を順番に実行します。

> **合否基準**: 5 問中 4 問以上で期待回答に合致した内容が返ること  
> **詳細手順**: [tests/e2e/us5-natural-language-test.md](../../tests/e2e/us5-natural-language-test.md) を参照

#### 質問スクリプト

| # | 質問 | 期待回答のキーワード |
|---|------|------------------|
| Q1 | `vmss-backend-prod の現在のインスタンス数と稼働状態を教えてください` | インスタンス数、Running / Stopped |
| Q2 | `過去 1 時間でエラーレートが最も高かったエンドポイントはどれですか？` | エンドポイントパス、エラーレート |
| Q3 | `今日の API レスポンスタイムは昨日と比べてどう変化していますか？` | 今日 vs 昨日の比較、数値または傾向 |
| Q4 | `現在のオートスケール設定を教えてください。スケールアウトの条件は何ですか？` | CPU 70%、最小・最大インスタンス数 |
| Q5 | `現在のインフラでパフォーマンスを改善するために推奨する変更はありますか？` | 具体的な推奨事項（根拠ある内容） |

各質問と回答をスクリーンショット（`ss-us5-q1.png` 〜 `ss-us5-q5.png`）として保存してください。

### シナリオ US6: 動的しきい値アラート比較

Azure Portal → Monitor → アラート で以下を確認:
- `alert-api-response-dynamic-prod`: 動的しきい値グラフ（青い許容帯域を確認）
- `alert-api-response-static-prod`: 静的しきい値との比較

```powershell
# 通常範囲内だが動的基準で異常となる遅延を注入
.\scripts\demo-inject-fault.ps1 -Scenario us6-network-delay
```

---

### シナリオ US8 【メインデモ】: 横断 E2E — 高負荷 → SRE Agent 検知 → VMSS スケールアウト → 自動解消

> **このシナリオが AIOps デモのクライマックスです。** Azure Monitor → SRE Agent → VMSS の 3 コンポーネントが自動連携するクローズドループを約 10 分でリアルタイムに観客へ見せます。

**事前確認**（デモ開始前）:
- バックエンド VMSS の現在インスタンス数を確認（例: 2 台）
- Azure Portal → vmss-backend-prod → スケーリング → 標準ルールが有効になっていること
- SRE Agent ダッシュボードを開いておく（Incidents タブ）
- Azure Monitor → アラート ページを別タブで開いておく

**ステップ 1: 高負荷注入**

```bash
# バックエンド API にスパイク負荷を注入（15 分間・通常の約 20 倍トラフィック）
export TARGET_URL="https://<AGW-パブリックIP>/api"
export DURATION_MIN=15
export RPS=200
bash scripts/demo-spike-load.sh
```

> 観客へ: *「今、書籍検索 API に大量リクエストを送り込んでいます」*

**ステップ 2: CPU 上昇を観察（〜2 分後）**

Azure Portal → vmss-backend-prod → メトリクス → CPU percentage で急上昇を確認。

> 観客へ: *「CPU 使用率が 70% を超えました。Azure Monitor が動的しきい値アラートを発報します」*

**ステップ 3: SRE Agent インシデント確認（〜3〜5 分後）**

SRE Agent ダッシュボード → Incidents で新規インシデントが自動起票されていることを確認。

確認すべき内容:
- インシデントタイトル（例: "Backend VMSS CPU utilization anomaly detected"）
- RCA サマリー: 高負荷による CPU 上昇の原因特定
- 推奨アクション: スケールアウトの承認

> 観客へ: *「SRE Agent が自動で根本原因を分析しました。対応策としてスケールアウトを提案しています」*

**ステップ 4: VMSS スケールアウト確認（〜5〜7 分後）**

Azure Portal → vmss-backend-prod → インスタンス で台数が 2 → 3（または 4）台に増加していることを確認。

> 観客へ: *「標準オートスケーリングが発動し、新しいインスタンスが自動追加されました」*

**ステップ 5: CPU 正常化を観察（〜7〜9 分後）**

新規インスタンスへ負荷が分散され、CPU 使用率が正常範囲（例: 30〜40%）に戻ることを確認。

**ステップ 6: SRE Agent インシデント解消確認（〜9〜10 分後）**

SRE Agent ダッシュボード → Incidents でインシデントが Mitigated/Resolved に遷移していることを確認。  
インシデントタイムラインに全ステップが記録されていることを確認:

| タイムライン項目 | 内容 |
|--------------|------|
| Alert Detected | CPU 動的しきい値超過検知 |
| Incident Created | RCA と推奨アクション |
| Scale-out Triggered | VMSS インスタンス追加 |
| Recovery Detected | CPU 正常化を検知 |
| Incident Mitigated | スケーリングによる自動対応完了 |

> 観客へ: *「高負荷発生から約 10 分で、AI が検知・診断・対応・解消まで自動で完結しました。人手介入はゼロです」*

**フォールバック（高負荷でCPUが上がらない場合）**:
```powershell
# Chaos Studio の CPU pressure を代替手段として使用
.\scripts\demo-inject-fault.ps1 -Scenario us2-cpu-pressure
```

---

## トラブルシューティング

| 症状 | 原因 | 対処 |
|------|------|------|
| 動的しきい値アラートが発報されない | 学習データ不足（3 日 / 30 サンプル未満） | `demo-warmup-load.sh` で追加データを蓄積 |
| 予測スケーリングが表示されない | 7 日未満のデータ | 引き続き負荷を流して蓄積 |
| SRE Agent が図書館システムを認識しない | RBAC ロール未付与 | `sre-agent-rbac.bicep` を再実行 |
| Chaos Studio 実験が失敗する | ターゲット未登録 | Azure Portal で Chaos Studio → ターゲット を確認 |

---

## クリーンアップ

デモ終了後、SRE Agent 関連リソースのみ削除する（図書館システムは残す）:

```powershell
az group delete --name rg-sre-shared-prod --yes --no-wait

# rg-library-vmss-prod 内の AIOps 追加リソースを削除
az monitor metrics alert delete --name alert-api-response-dynamic-prod --resource-group rg-library-vmss-prod
az monitor metrics alert delete --name alert-cpu-dynamic-prod --resource-group rg-library-vmss-prod
az monitor metrics alert delete --name alert-api-response-static-prod --resource-group rg-library-vmss-prod
az monitor metrics alert delete --name alert-cpu-static-prod --resource-group rg-library-vmss-prod
```
