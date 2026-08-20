# 研究報告: AIOps / SRE Agent デモユースケース

**フィーチャー**: 002-aiops-sre-agent-demo  
**作成日**: 2026-06-11  
**ステータス**: 確定

---

## セクション 1: Azure SRE Agent の可用性と機能

### 決定
**Azure SRE Agent は一般提供（GA）。英語インターフェースのみ対応。**

### 根拠
- **ステータス**: GA（一般提供）、Azure Commercial cloud のみ
- **言語**: 英語のみ（日本語インターフェース不可）

**主要機能**:
| 機能 | 概要 |
|------|------|
| インシデント自動トリアージ | アラート受信後、自動で根本原因分析（RCA）を実施し影響範囲を特定 |
| ランブック実行 | Azure CLI / REST API 経由で VM 再起動・VMSS 操作等を自動実行。承認フロー有り |
| 自然言語 Q&A | Log Analytics / Application Insights に対して自然言語でクエリを生成・実行して回答 |
| 監視統合 | Azure Monitor、Log Analytics Workspace、Application Insights、Grafana と統合 |
| インシデント管理連携 | PagerDuty、ServiceNow と連携可能（本デモではスタンドアロン） |
| スケジュールワークフロー | 定期的なプロアクティブ監視タスクの自動実行 |

**RBAC 要件（クロス RG アクセス）**:
SRE Agent のマネージドアイデンティティに対し、`rg-library-vmss-prod` に以下を付与:

| ロール | スコープ | 用途 |
|--------|----------|------|
| Monitoring Reader | `rg-library-vmss-prod` | メトリクス・アラート・ログ読み取り |
| Reader | `rg-library-vmss-prod` | リソース情報読み取り |
| Virtual Machine Contributor | `rg-library-vmss-prod` | VM / VMSS 再起動・修復 |
| Key Vault Secrets User | `rg-library-vmss-prod` の Key Vault | ランブック実行時のシークレット参照 |

**クロス RG 構成の可否**: `rg-sre-shared-prod` に SRE Agent を配置し `rg-library-vmss-prod` を監視する構成はサポートされる。

**リージョン制約**: **SRE Agent は Japan East に対応していない**。`rg-sre-shared-prod` は `eastus` など対応リージョンに配置する。監視対象の `rg-library-vmss-prod`（Japan East）はクロスリージョン参照で問題なし。

### 検討した代替案
- Azure Automation Runbook: 学習・RCA 機能なし
- Azure Logic Apps: SRE 固有のインテリジェンスなし
- カスタムスクリプト: 運用負担が高い

---

## セクション 2: VMSS 予測オートスケーリング

### 決定
**Predictive Autoscale は GA。Percentage CPU（平均集計）のみ対応。最低 7 日の学習データが必要。**

### 根拠

**動作原理**:
- 機械学習で過去の CPU 負荷パターンを学習し、将来の需要を予測
- 実際の負荷増加前（最大 60 分前）にインスタンスをプロビジョニング
- Scale-out のみ対応（Scale-in は標準オートスケールルールで制御）

**データ要件**:
| 期間 | 状態 |
|------|------|
| 7 日未満 | 「モデルが学習中」メッセージ表示、スケーリング不実行 |
| 7 日以上 | 基本的な予測スケーリングが有効化 |
| 15 日以上 | 最大精度でのスケーリング |

**有効化方法（Bicep）**:
```bicep
resource autoscaleSettings 'Microsoft.Insights/autoscalesettings@2022-10-01' = {
  properties: {
    predictiveAutoscalePolicy: {
      scaleMode: 'Enabled'  // または 'ForecastOnly'（デモ用途にはまず Forecast Only で確認推奨）
    }
  }
}
```

**デモ用データ蓄積戦略**:
- 疑似負荷ツール（Azure Chaos Studio の CPU pressure または k6 による API 負荷）で 7 日分相当のメトリクスを蓄積
- または Forecast Only モードでデモ観客にグラフだけ見せる（スケーリング未実行で安全）

### 検討した代替案
- スケジュールベース: 機械学習なし、AIOps としてのデモ価値が低い
- 標準メトリックベース: リアクティブのみ、予測機能なし

---

## セクション 3: Azure Chaos Studio（障害注入）

### 決定
**Azure Chaos Studio を採用。`rg-library-vmss-prod` のリソースのみをターゲットとしてスコープ制限する。**

### 根拠

**サポートされる障害種別（デモで使用するもの）**:
| フォルト | 種別 | 用途 |
|---------|------|------|
| VM Shutdown | Service-Direct | バックエンド VM 停止シナリオ（US1） |
| CPU Pressure | Agent-Based | 高負荷パフォーマンス劣化シナリオ（US2） |
| Network Delay | Agent-Based | レスポンスタイム劣化シナリオ（US6） |
| VM Shutdown (DB) | Service-Direct | DB フェイルオーバーシナリオ（US3） |

**スコープ制限の実現**:
1. Chaos Studio の Target を `rg-library-vmss-prod` 内のリソース（VMSS インスタンス・DB VM）のみに限定
2. Chaos Experiment の実行ロールを `rg-library-vmss-prod` のみへの権限に制限
3. Experiment 実行前後に SRE Agent の監視状態を確認

**代替アプローチ（シンプルデモ向け）**:
- `az vm stop` / `az vmss scale` コマンドで手動停止（Chaos Studio 不要で最小構成）
- デモ環境規模（10 ユーザー想定）ではこちらで十分

### 検討した代替案
- az vm stop の手動実行: シンプルだが CPU pressure・network delay は不可
- Gremlin などサードパーティ: Azure ネイティブ統合なし

**採用判断**: デモ段階では `az vm stop` から始め、CPU pressure / Network delay が必要になった時点で Chaos Studio を追加導入する段階的アプローチを推奨。

---

## セクション 4: 動的しきい値アラート - デモ準備要件

### 決定
**最低 3 日間 / 30 サンプル以上の学習データが必要。週次パターン検出には 3 週間。バックフィルで初期化を加速できる。**

### 根拠

**学習タイムライン**:
| 期間 | アラート状態 |
|------|------------|
| 3 日・30 サンプル未満 | アラート発報なし |
| 3 日・30 サンプル以上 | 基本的な異常検知が有効 |
| 3 週間以上 | 週次季節性パターンを含む完全な学習完了 |

**デモ用推奨設定**:
| 設定 | 推奨値 | 理由 |
|------|--------|------|
| Threshold | Dynamic | 自動算出 |
| Aggregation Type | Average（Maximum 以外） | 安定した学習 |
| Threshold Sensitivity | Medium または Low | ノイズ削減 |
| Lookback Period | 6〜12 時間 | 適切な文脈収集 |
| Number of Violations | 複数（2〜4 回） | 瞬間的外れ値の誤検知防止 |

**バックフィルによるデモ準備**:
- Application Insights のカスタムメトリクス API で過去 10 日分の合成データを事前投入
- 通常時: CPU 20% 前後の正弦波パターン（時間帯による変動）
- 障害注入用: 特定時刻に突発的スパイクが含まれるパターン

**Application Insights カスタムメトリクスとの互換性**: サポートあり。Log Search Alert Rules でも動的しきい値が使用可能（ただし 1 分頻度は非対応）。

### 検討した代替案
- 静的しきい値のみ: デモとして「AI が自動算出する」という訴求ができない
- Azure Monitor スマート検出: カスタマイズ性が低く、デモでの操作が困難

---

## セクション 5: インフラ構成の整理（tech-agnostic ではなく設計上の確認）

### 既存インフラとの整合性

| 既存コンポーネント | 参照場所 | デモへの活用 |
|-----------------|---------|------------|
| `law-library-vmss-prod` (Log Analytics) | `infra/modules/monitoring.bicep` | SRE Agent の参照先として利用（A案確定） |
| `appi-library-vmss-prod` (Application Insights) | `infra/modules/monitoring.bicep` | API レスポンスタイムメトリクスの取得元 |
| `ag-library-vmss-prod` (Action Group) | `infra/modules/monitoring.bicep` | 図書館システム専用 Action Group として継続利用 |
| `alert-vm-heartbeat-${env}` (既存アラートルール) | `infra/modules/monitoring.bicep` | 既存の VM ハートビートアラートをデモ US1 に活用 |
| Backend VMSS | `infra/modules/backend-vmss.bicep` | 予測オートスケーリング・動的しきい値の対象 |
| Frontend VMSS | `infra/modules/frontend-vmss.bicep` | 監視対象として追加 |
| DB VM (primary/standby) | `infra/modules/db-vms.bicep` | DB フェイルオーバーシナリオの対象 |

### 新規追加が必要なインフラコンポーネント

| コンポーネント | RG | 種別 |
|-------------|-----|------|
| SRE Agent リソース | `rg-sre-shared-prod` | 新規作成 |
| RBAC ロール割り当て | `rg-library-vmss-prod`（スコープ） | 新規作成 |
| Predictive Autoscale 設定 | `rg-library-vmss-prod` | 既存 VMSS の設定更新 |
| 動的しきい値アラートルール（レスポンスタイム） | `rg-library-vmss-prod` | 新規作成 |
| 動的しきい値アラートルール（CPU） | `rg-library-vmss-prod` | 新規作成 |
| 静的しきい値アラートルール（比較用） | `rg-library-vmss-prod` | 新規作成 |
| Chaos Studio Experiments | `rg-library-vmss-prod` | 新規作成（段階的） |
| Chaos Agent 拡張機能（CPU pressure 使用時） | `rg-library-vmss-prod` の VMSS | 段階的に追加 |
| Logic Apps ワークフロー（日次ヘルスチェック用） | `rg-sre-shared-prod` | 新規作成 |
| Teams Webhook URL シークレット | `rg-library-vmss-prod` の Key Vault | 新規シークレット追加 |
| デモ用疑似負荷スクリプト | リポジトリ `scripts/` | 新規ファイル |
| デモ台本ドキュメント | `specs/002-aiops-sre-agent-demo/` | 新規ファイル |

---

## セクション 6: US7 — 日次ヘルスチェック Teams 通知（差分リサーチ）

### 6-1. スケジュール実行アーキテクチャ

**決定**: Azure SRE Agent の**ネイティブ「スケジュールされたタスク（Scheduled Tasks）」機能**を使用する。Logic Apps / Azure Automation などの外部サービスは不要。

**根拠** ([公式ドキュメント](https://learn.microsoft.com/ja-jp/azure/sre-agent/scheduled-tasks)):
- SRE Agent には定期実行タスクの管理機能が組み込まれており、自然言語でタスク内容を記述してスケジュールを設定するだけで動作する
- 実行のたびに「計画 → データソースへのクエリ → 推論 → アクション可能な概要生成」の会話スレッドが自動作成される
- タスクダッシュボード（左サイドバー > スケジュールされたタスク）から全タスクを管理・編集できる
- cron ジョブと異なり、コネクタ・ツール・ナレッジ・メモリを活用してコンテキストを理解した結果を生成する

**タスクプロンプト例（日本語で記述可）**:
```
rg-library-vmss-prod 内の全コンポーネント（フロントエンド VMSS・バックエンド VMSS・DB VM）の
正常性を確認する。過去 24 時間以内の再起動、CPU 使用率が 80% を超えたコンポーネント、
またはエラー率が 1% を超えたサービスを報告する。
現在のエラー率を前日平均と比較し、結果を Teams チャネルに投稿する。
```

**スケジュール設定**: 毎日 08:00 JST（= 23:00 UTC）

**代替案**:
- Logic Apps 繰り返しトリガー: SRE Agent のインテリジェンス（相関分析・推奨アクション）が使えない
- Azure Functions タイマートリガー: カスタムコード実装が必要でメンテナンスコストが高い

### 6-2. Teams 通知方式

**決定**: Azure SRE Agent の**ネイティブ Teams コネクタ**（Builder > Connectors > Microsoft Teams）を使用する。Incoming Webhook・Logic Apps・Power Automate は不要。

**根拠** ([公式ドキュメント](https://learn.microsoft.com/ja-jp/azure/sre-agent/send-notifications)):
- SRE Agent には **Outlook** と **Microsoft Teams** の組み込みコネクタが搭載されている
- Teams コネクタは OAuth サインインフローで接続し、認証済みユーザーとして指定チャネルへ投稿できる
- 投稿できる操作: チャネルへメッセージ投稿・既存スレッドへ返信・チャネルメッセージ読み取り
- 送信メッセージには「Sent by Azure SRE Agent（UTC タイムスタンプ付き）」フッターが自動付与される
- Scheduled Tasks と Teams コネクタを組み合わせることで「毎日定刻にヘルスレポートを Teams 投稿」が実現できる

**設定方法**: SRE Agent ポータル > Builder > Connectors > Microsoft Teams > OAuth でサインイン

**制約**:
- Teams メッセージは HTML 形式（Markdown 不可）。エージェントが自動的に HTML 変換して送信する
- 1 つの SRE Agent インスタンスにつき Teams コネクタは 1 つのみ設定可能
- 送信者は OAuth 認証したユーザーアカウントとなる（サービスプリンシパル・Managed Identity 不可）

**代替案（廃止予定のため採用しない）**:
- Office 365 Connectors（旧 Incoming Webhook）: 2026 年内に廃止予定

### 6-3. 日次ヘルスレポートのコンテンツ

SRE Agent の Scheduled Tasks がコネクタ・Log Analytics・Azure Monitor を横断して自動収集する内容:

| 項目 | 収集元 | 内容 |
|------|--------|------|
| コンポーネント稼働状態 | Log Analytics ハートビート | 🟢正常 / 🟡要確認 / 🔴障害 |
| CPU 平均使用率 | Azure Monitor メトリクス | Frontend/Backend VMSS の過去 24h 平均 |
| 利用可能メモリ | Log Analytics Perf ログ | Frontend/Backend VMSS の過去 24h 平均 |
| DB VM ハートビート | Log Analytics | primary/standby の最終応答時刻 |
| アラート発報件数 | Azure Monitor Alerts API | 過去 24h の rg-library-vmss-prod 内アラート数 |
| 前日比較 | Log Analytics / メモリ機能 | エラー率・CPU を前日平均と比較 |
| 推奨アクション | SRE Agent 推論 | 検出された懸念事項に対する次のステップ |

### 6-4. 追加インフラ（US7 向け）

| 追加コンポーネント | 場所 | 変更内容 |
|-----------------|------|---------|
| Teams コネクタ設定 | SRE Agent ポータル（`rg-sre-shared-prod`） | Builder > Connectors > Microsoft Teams で OAuth 設定 |
| Scheduled Task 定義 | SRE Agent ポータル | 日次ヘルスチェックタスクを登録 |

**追加 Azure リソース**: なし（Logic Apps・Key Vault シークレット・Incoming Webhook 等は不要）
