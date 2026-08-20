# アーキテクチャ決定記録（ADR）

本ファイルはプロジェクト全体のアーキテクチャ決定を一元管理する。
新規決定を追記する際は末尾に追加し、連番を振ること。テンプレートは `.specify/templates/adr-template.md` を参照。

---

## 目次

| ADR | タイトル | ステータス | 日付 |
|-----|---------|-----------|------|
| [ADR-001](#adr-001) | フロントエンドフレームワークに React 18 + TypeScript + Vite を採用 | accepted | 2026-05-29 |
| [ADR-002](#adr-002) | バックエンドフレームワークに Spring Boot 3.x（Java 21 LTS）を採用 | accepted | 2026-05-29 |
| [ADR-003](#adr-003) | 認証方式に JWT（ステートレス）を採用 | accepted | 2026-05-29 |
| [ADR-004](#adr-004) | DB 層に PostgreSQL 16 on VM + pg_auto_failover を採用 | accepted | 2026-05-29 |
| [ADR-005](#adr-005) | ロードバランサーに Application Gateway（外部）+ Internal LB（内部）を採用 | accepted | 2026-05-29 |
| [ADR-006](#adr-006) | 監視基盤に Azure Monitor + Log Analytics + Application Insights を採用 | accepted | 2026-05-29 |
| [ADR-007](#adr-007) | ネットワークトポロジーにハブスポーク構成 + Azure Firewall を採用 | accepted | 2026-05-29 |
| [ADR-008](#adr-008) | インフラ IaC に Azure Bicep（モジュール構成）を採用 | accepted | 2026-05-29 |
| [ADR-009](#adr-009) | テスト戦略にテスト先行実装（TDD）+ Testcontainers を採用 | accepted | 2026-05-29 |
| [ADR-010](#adr-010) | VMSS VM サイズに Standard_D2s_v3 を採用（Standard_B2s から変更） | accepted | 2026-05-29 |
| [ADR-011](#adr-011) | VMSS 認証方式にユーザー名 + パスワード（ID/PW）を採用 | accepted | 2026-05-29 |
| [ADR-012](#adr-012) | Key Vault 名前パターンに短縮形を採用 | accepted | 2026-05-29 |
| [ADR-013](#adr-013) | 必要な Azure リソースプロバイダーセットを確定 | accepted | 2026-05-29 |
| [ADR-014](#adr-014) | NSG を AGW サブネット用とフロントエンドサブネット用に分離 | accepted | 2026-05-30 |
| [ADR-015](#adr-015) | cloud-init の Azure CLI を廃止し IMDS 直接 curl に変更 | accepted | 2026-05-30 |
| [ADR-016](#adr-016) | AGW TLS 終端に UserAssigned Managed Identity + Key Vault 証明書参照を採用 | accepted | 2026-06-05 |
| [ADR-017](#adr-017) | SRE Agent を図書館システムとは別 RG（`rg-sre-shared-prod` / `eastus`）に配置 | accepted | 2026-06-11 |
| [ADR-018](#adr-018) | SRE Agent の監視対象 RG へのクロス RG RBAC に組み込みロール 4 種を採用 | accepted | 2026-06-11 |
| [ADR-019](#adr-019) | Log Analytics Workspace は既存 `law-library-vmss-prod` をそのまま参照（新設なし） | accepted | 2026-06-11 |
| [ADR-020](#adr-020) | 動的しきい値アラートはメトリクスごとに個別ルールとして設定 | accepted | 2026-06-11 |
| [ADR-021](#adr-021) | 障害注入スコープを `rg-library-vmss-prod` に限定 | accepted | 2026-06-11 |
| [ADR-022](#adr-022) | Teams 通知に SRE Agent ネイティブ Teams コネクタ（OAuth）を採用 | accepted | 2026-06-11 |
| [ADR-023](#adr-023) | 日次ヘルスチェックに SRE Agent ネイティブ Scheduled Tasks を採用（Logic Apps 不使用） | accepted | 2026-06-11 |
| [ADR-024](#adr-024) | US8 横断 E2E デモの負荷注入スクリプトを学習用（warmup）とスパイク用（spike）に分離 | accepted | 2026-06-11 |
| [ADR-025](#adr-025) | VMSS 標準オートスケーリングルール（CPU > 70% / 5 分 / +1 インスタンス）を US8 デモ用に設定 | accepted | 2026-06-11 |
| [ADR-026](#adr-026) | ChaosLinuxAgent の Ubuntu 22.04 での libssl1.1 依存問題に CustomScript + provisionAfterExtensions で対応 | accepted | 2026-06-17 |
| [ADR-027](#adr-027) | ロールを `users.role` 列で保持（専用テーブルを設けない） | accepted | 2026-08-17 |
| [ADR-028](#adr-028) | 認可情報を JWT の role クレームで伝搬 | accepted | 2026-08-17 |
| [ADR-029](#adr-029) | 認可の強制に SecurityConfig パスベース認可を採用 | accepted | 2026-08-17 |
| [ADR-030](#adr-030) | `loans` は `collection_id` を参照 | accepted | 2026-08-17 |
| [ADR-031](#adr-031) | フロントエンド UI に MUI（デフォルト Material テーマ）を採用 | accepted | 2026-08-17 |
| [ADR-032](#adr-032) | 貸出履歴はシードデータで提供（貸出/返却操作はスコープ外） | accepted | 2026-08-17 |
| [ADR-033](#adr-033) | 予約を機能実装し `reservations` テーブルで状態管理する | accepted | 2026-08-17 |

---

## ADR-001

### フロントエンドフレームワークに React 18 + TypeScript + Vite を採用

**ステータス**: accepted | **日付**: 2026-05-29 | **関連 ADR**: なし

#### コンテキスト

仕様はフロントエンドを TypeScript で実装することを前提としている。
VMSS 上の nginx で静的ファイルとして配信する構成のため、フレームワークとビルドツールの選定が必要だった。

#### 決定内容

**React 18 + TypeScript 5.x を採用し、ビルドツールは Vite を使用する。**

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|-----------|
| React 18 + TypeScript + Vite（採用） | SPA、軽量ビルド、豊富なテストエコシステム | — |
| Next.js | SSR・静的生成対応 | 書籍検索・認証の 2 画面のみで SSR 機能が不要、過剰 |
| Vue.js + TypeScript | 代替 SPA フレームワーク | 仕様 TypeScript 指定のため React が整合的 |
| Angular | TypeScript ネイティブ | 10 ユーザー・2 画面の規模に対してボイラープレートが多すぎる |

#### 結果・影響

- Vite ビルド成果物（静的ファイル）を VMSS 上の nginx で配信するアーキテクチャに自然に適合する
- Vitest + React Testing Library + MSW によるテスト環境が整備される
- SSR を後から追加する場合は Next.js への移行が必要（仕様上そのような要件はない）

#### 関連ドキュメント

`specs/001-library-book-search/research.md` セクション 2、`frontend/package.json`

---

## ADR-002

### バックエンドフレームワークに Spring Boot 3.x（Java 21 LTS）を採用

**ステータス**: accepted | **日付**: 2026-05-29 | **関連 ADR**: ADR-003

#### コンテキスト

仕様はバックエンドを Java で実装することを前提としている。
REST API・JWT 認証・PostgreSQL アクセス・VMSS 上でのプロセス起動を実現するフレームワークを選定する必要があった。

#### 決定内容

**Spring Boot 3.x（Java 21 LTS）を採用する。ビルド成果物は実行可能 JAR とし、VMSS の cloud-init でダウンロード・起動する。**

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|-----------|
| Spring Boot 3.x / Java 21 LTS（採用） | 実績豊富、Jakarta EE 10、LTS サポート | — |
| Quarkus | GraalVM ネイティブイメージ対応、起動高速 | 採用実績・エコシステム面で Spring Boot を優先 |
| Jakarta EE（Payara / WildFly） | フルスタック Java EE | 設定複雑度が高く VMSS 環境での運用が煩雑 |
| Node.js（Express） | TypeScript 統一スタックが可能 | Java 指定の仕様要件に不適合 |

#### 結果・影響

- Java 21 LTS により 2031 年 9 月まで長期サポートが確保される
- Spring Security・Spring Data JPA・JJWT の統合が容易
- JVM 起動時間（数秒）が発生するため、スケールアウト後のインスタンスがヘルスチェックに通るまでわずかに時間がかかる（Azure の graceful startup 設定で対応）

#### 関連ドキュメント

`specs/001-library-book-search/research.md` セクション 3、`backend/pom.xml`、`infra/scripts/backend-cloud-init.yml`

---

## ADR-003

### 認証方式に JWT（ステートレス）を採用

**ステータス**: accepted | **日付**: 2026-05-29 | **関連 ADR**: ADR-002

#### コンテキスト

VMSS 上の複数バックエンド VM でセッションを共有するには、分散セッションストア（Redis 等）が必要になる。
サンプルシステムでは追加コンポーネントを極力減らす方針のため、認証方式の選定が必要だった。

#### 決定内容

**JWT（JSON Web Token）によるステートレス認証を採用する。JWT 署名鍵は Azure Key Vault に格納する。**

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|-----------|
| JWT（採用） | ステートレス、VMSS に自然に適合 | — |
| Redis + セッション管理 | セッション共有が容易 | 追加 VM/サービスが必要でシステム複雑度が増加する |
| サーバーサイドセッション（スティッキー） | 単純 | 特定インスタンス障害時にセッションが失われる。VMSS のスケールアウトと相性が悪い |

#### 結果・影響

- VMSS の複数インスタンス間でセッション一貫性が保たれる（FR-007 準拠）
- JWT 有効期限 1 時間（サンプルシステムのため短め）
- パスワードは bcrypt でハッシュ化して保存する（SC 要件準拠）
- ログイン失敗メッセージを「ID またはパスワードが正しくありません」に統一し、ID の存在確認を防ぐ（SC-005 準拠）

#### 関連ドキュメント

`specs/001-library-book-search/research.md` セクション 4、`infra/modules/keyvault.bicep`

---

## ADR-004

### DB 層に PostgreSQL 16 on VM + pg_auto_failover を採用

**ステータス**: accepted | **日付**: 2026-05-29 | **関連 ADR**: ADR-001

#### コンテキスト

仕様（FR-007）は「各層で 1 台の VM が停止してもサービスを継続できる冗長性」を要求している。
DB 層の冗長化方式として VMSS・マネージドサービス・VM ペアの 3 択を検討した。

#### 決定内容

**DB 層は VMSS を使わず、primary + replica の 2VM 構成（Standard_D2s_v3）と pg_auto_failover による自動フェイルオーバーで冗長性を実現する。**

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|-----------|
| PostgreSQL on VM × 2 + pg_auto_failover（採用） | primary/replica、pg_auto_failover で自動昇格 | — |
| Azure Database for PostgreSQL Flexible Server | マネージドサービス、自動 HA | 要件が「VM 上での構築」を前提としており不適合 |
| PostgreSQL on VMSS | スケールアウト対応 | ステートフルなためスケールイン時にデータ消失リスクがある |
| PostgreSQL on VM × 1（冗長なし） | シンプル | FR-007（1 台停止でもサービス継続）を満たせない |

#### 結果・影響

- FR-007 を満たす最小構成で実現できる
- primary → replica の昇格後、Internal LB のルール更新が手動で必要
- VMSS のような自動スケールアウトはできない（利用規模 10 ユーザーでは問題なし）

#### 関連ドキュメント

`specs/001-library-book-search/research.md` セクション 1、`infra/modules/db-vms.bicep`

---

## ADR-005

### ロードバランサーに Application Gateway（外部）+ Internal LB（内部）を採用

**ステータス**: accepted | **日付**: 2026-05-29 | **関連 ADR**: ADR-007

#### コンテキスト

フロントエンド・バックエンド・DB の 3 層構成において、それぞれの通信経路でのロードバランシング方式を選定する必要があった。

#### 決定内容

**外部（インターネット → フロントエンド VMSS）: Azure Application Gateway（L7、SSL 終端）を採用する。
内部（フロントエンド → バックエンド VMSS）: Azure Internal Load Balancer（L4）を採用する。**

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|-----------|
| Application Gateway + Internal LB（採用） | L7 外部 + L4 内部 | — |
| Azure Front Door | グローバル CDN + LB | 単一リージョン構成のため過剰 |
| nginx on VM（外部） | ソフトウェア LB | 高可用性確保に追加 VM が必要 |
| Azure Load Balancer（外部） | L4 のみ | SSL 終端・パスベースルーティングができない |

#### 結果・影響

- Application Gateway で SSL 終端を行い、バックエンド通信は HTTP で簡略化できる
- WAF（Web Application Firewall）は任意とするが、Application Gateway は WAF 有効化に対応しており将来的な拡張が容易
- Application Gateway の SKU（Standard_v2）は最低 1 インスタンスで月額コストが発生する

#### 関連ドキュメント

`specs/001-library-book-search/research.md` セクション 5、`infra/modules/frontend-vmss.bicep`

---

## ADR-006

### 監視基盤に Azure Monitor + Log Analytics + Application Insights を採用

**ステータス**: accepted | **日付**: 2026-05-29 | **関連 ADR**: なし

#### コンテキスト

仕様（FR-008）は「OS プロセス以上の監視」を要求している。
VMSS/VM の OS・プロセスレベルの監視とアプリケーション層の可観測性を実現する監視基盤を選定する必要があった。

#### 決定内容

**Azure Monitor Agent（AMA）を全 VM にインストールし、Log Analytics Workspace にログ・メトリクスを集約する。バックエンドには Application Insights を統合する。アラートは Azure Monitor アラートルール + Action Group（メール）で通知する。**

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|-----------|
| Azure Monitor + Log Analytics + App Insights（採用） | Azure ネイティブ、Bicep で IaC 化容易 | — |
| Prometheus + Grafana | OSS 標準監視スタック | 追加 VM が必要でサンプルシステムの複雑度が増加する |
| Datadog | SaaS 統合監視 | コスト面と設定複雑度から不採用 |

#### 結果・影響

- FR-008（OS プロセス以上の監視）を Azure ネイティブのみで実現できる
- Log Analytics Workspace・Application Insights・アラートルールすべてを Bicep で IaC 化
- `Microsoft.OperationalInsights` および `Microsoft.AlertsManagement` プロバイダーの登録が必要（ADR-013 参照）

#### 関連ドキュメント

`specs/001-library-book-search/research.md` セクション 6、`infra/modules/monitoring.bicep`

---

## ADR-007

### ネットワークトポロジーにハブスポーク構成 + Azure Firewall を採用

**ステータス**: accepted | **日付**: 2026-05-29 | **関連 ADR**: なし

#### コンテキスト

仕様（FR-009）は「インターネットインバウンドをファイアウォール経由にする」を要求している。
ネットワークトポロジーとして単一 VNet・フラット構成・ハブスポーク構成を検討した。

#### 決定内容

**ハブスポーク構成を採用する。ハブ VNet（`hub-vnet`）に Azure Firewall Standard を配置し、スポーク VNet（`spoke-vnet`）にアプリケーションリソースを配置する。UDR によりインターネット宛トラフィックを Firewall 経由に強制する。**

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|-----------|
| ハブスポーク + Azure Firewall Standard（採用） | 将来拡張容易、FR-009 準拠 | — |
| NSG のみ | シンプル | L4 制御のみでアプリケーション層フィルタリングが不可能。将来要件に対応できない |
| 単一 VNet（フラット） | 最シンプル | Firewall の集中配置ができず FR-009 を満たせない |
| Azure Firewall Premium | 高機能 FW | サンプルシステムにはコスト過剰。将来の設計変更で対応 |

#### 結果・影響

- FR-009 を満たす。将来の別システムスポーク追加時も同一 FW ポリシーで統制できる
- Azure Firewall Standard の月額コストが発生する（サンプルシステムとしてはコスト大だが仕様要件優先）
- VNet ピアリングの管理が必要

#### 関連ドキュメント

`specs/001-library-book-search/research.md` セクション 9、`infra/modules/hub-network.bicep`、`infra/modules/firewall.bicep`、`infra/modules/spoke-network.bicep`

---

## ADR-008

### インフラ IaC に Azure Bicep（モジュール構成）を採用

**ステータス**: accepted | **日付**: 2026-05-29 | **関連 ADR**: ADR-010、ADR-011、ADR-012、ADR-013

#### コンテキスト

Azure リソースをコードで管理（IaC）する方式を選定する必要があった。
デプロイ単位はサブスクリプションスコープで、リソースグループも Bicep 内で自動作成する構成とした。

#### 決定内容

**Azure Bicep をモジュール構成で採用する。`targetScope = 'subscription'` とし、リソースグループ・全モジュールを `main.bicep` から一括デプロイする。シークレットは `readEnvironmentVariable()` で環境変数から読み込み、ファイルに平文記録しない。**

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|-----------|
| Azure Bicep（採用） | Azure ネイティブ DSL、ARM テンプレートに変換 | — |
| Terraform | マルチクラウド対応 IaC | Azure 専用プロジェクトのため Bicep で十分。追加ツールチェーン不要 |
| ARM テンプレート（JSON） | Azure 標準 | Bicep は ARM の抽象化であり可読性・保守性が高い |
| Azure CLI スクリプト | 手続き型 | 冪等性の確保が困難、差分検出ができない |

#### 結果・影響

- `az deployment sub what-if` による事前差分確認が可能
- シークレット（JWT 鍵・DB パスワード・VMSS パスワード）は環境変数経由で渡すため Git 管理ファイルに平文が残らない
- `main.prod.bicepparam` は `.gitignore` 対象とし、prod 環境固有設定をリポジトリに含めない

#### 関連ドキュメント

`specs/001-library-book-search/research.md` セクション 7、`infra/main.bicep`、`deploy-guide.md`

---

## ADR-009

### テスト戦略にテスト先行実装（TDD）+ Testcontainers を採用

**ステータス**: accepted | **日付**: 2026-05-29 | **関連 ADR**: なし

#### コンテキスト

コンスティテューション原則（テスト駆動）に従い、テストを実装前に作成する方針を確定する必要があった。
バックエンドの DB 統合テストでは実際の PostgreSQL との接続が必要だった。

#### 決定内容

**フロントエンドは Vitest + React Testing Library + MSW を採用する。バックエンドは JUnit 5 + Testcontainers（PostgreSQL コンテナ）を採用する。インフラは `az bicep build` + `az deployment sub what-if` で検証する。実装前にテストコードを作成し、Red → Green のサイクルで開発する。**

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|-----------|
| Testcontainers（採用） | テストごとに PostgreSQL コンテナを起動 | — |
| H2（インメモリ DB） | 軽量、依存なし | PostgreSQL 固有の構文・動作と差異があり本番と乖離する |
| 実際の Azure DB 接続 | 完全な統合テスト | CI 環境で Azure 接続が必要になりポータビリティが低い |
| Jest（フロントエンド） | React の一般的テストツール | Vite プロジェクトでは Vitest の方が設定が単純で高速 |

#### 結果・影響

- Testcontainers により PostgreSQL 本番環境と同一のエンジンでテストでき、差異による不具合を防ぐ
- Docker が開発環境に必要（Testcontainers の前提）
- MSW によりバックエンド API をモックすることでフロントエンドテストがバックエンドに依存しない

#### 関連ドキュメント

`specs/001-library-book-search/research.md` セクション 8、`backend/pom.xml`、`frontend/package.json`

---

## ADR-010

### VMSS VM サイズに Standard_D2s_v3 を採用（Standard_B2s から変更）

**ステータス**: accepted | **日付**: 2026-05-29 | **関連 ADR**: ADR-008

#### コンテキスト

フロントエンド・バックエンド VMSS の VM サイズとして当初 `Standard_B2s`（2vCPU / 4GB RAM）を設定していた。
`az deployment sub create` を実行したところ Japan East リージョンで `SkuNotAvailable` エラーが発生した。
DB VM は当初から `Standard_D2s_v3` を使用しており Japan East で正常稼働している実績がある。

#### 決定内容

**フロントエンド・バックエンド VMSS の VM サイズを `Standard_D2s_v3`（2vCPU / 8GB RAM）に変更する。**

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|-----------|
| `Standard_D2s_v3`（採用） | 2vCPU / 8GB RAM、DB VM と同サイズ、Japan East で実績あり | — |
| `Standard_B2s` | 2vCPU / 4GB RAM、バースト型 | Japan East で `SkuNotAvailable`（サブスクリプション制限） |
| `Standard_B2ms` | 2vCPU / 8GB RAM、バースト型 | 同系列のため同様に制限される可能性がある |

#### 結果・影響

- Japan East での実際のデプロイが可能になる
- 全 VM 層で `Standard_D2s_v3` に統一され、運用・コスト見積もりが単純化される
- B2s（4GB RAM）に対して D2s_v3（8GB RAM）はわずかにコストが高い（サンプルシステムのためトレードオフ許容）

#### 関連ドキュメント

`infra/modules/backend-vmss.bicep`、`infra/modules/frontend-vmss.bicep`

---

## ADR-011

### VMSS 認証方式にユーザー名 + パスワード（ID/PW）を採用

**ステータス**: accepted | **日付**: 2026-05-29 | **関連 ADR**: ADR-008

#### コンテキスト

VMSS の Linux osProfile で `disablePasswordAuthentication: true` かつ `publicKeys: []`（空）を設定していた。
`az deployment sub create` を実行したところ以下のエラーが発生した：

```
InvalidParameter: Authentication using either SSH or by user name and password must be enabled in Linux profile.
```

Azure は SSH 公開鍵もパスワードも設定されていない状態を拒否する。

#### 決定内容

**VMSS の Linux 認証方式をユーザー名（`azureuser`）+ パスワードに変更する。パスワードは `VMSS_ADMIN_PASSWORD` 環境変数経由で `vmssAdminPassword` Bicep パラメーターとして渡す。**

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|-----------|
| ID/PW 認証（採用） | `disablePasswordAuthentication: false` + `adminPassword` | — |
| SSH 公開鍵認証 | `disablePasswordAuthentication: true` + 実際の公開鍵 | デプロイ時に公開鍵ファイルの管理が必要。VMSS インスタンスへの直接 SSH 接続は運用上想定しない（cloud-init による自動セットアップ） |

#### 結果・影響

- パスワードは環境変数経由でのみ渡され、ファイルに平文記録されない
- SSH 公開鍵認証より一般的にセキュリティ強度は低い。ただし VMSS インスタンスは NSG によりインターネットから直接アクセス不可のため実質的なリスクは低い
- `VMSS_ADMIN_PASSWORD` の安全な管理が運用上の責任となる

#### 関連ドキュメント

`infra/modules/backend-vmss.bicep`、`infra/modules/frontend-vmss.bicep`、`infra/main.bicep`

---

## ADR-012

### Key Vault 名前パターンに短縮形を採用

**ステータス**: accepted | **日付**: 2026-05-29 | **関連 ADR**: ADR-008

#### コンテキスト

Key Vault の名前として当初 `kv-library-${env}-${uniqueString(resourceGroup().id)}` を設定していた。
Azure Key Vault の名前は **3〜24 文字** の制約がある。
`kv-library-prod-<13文字>` は最大 29 文字となり制約を超過する。

#### 決定内容

**Key Vault 名を `kv-${env}-${take(uniqueString(resourceGroup().id), 8)}` パターンに変更する。最大長は `kv-prod-12345678` = 16 文字で制限を満たす。**

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|-----------|
| `kv-${env}-${take(..., 8)}`（採用） | 最大 16 文字、グローバル一意性を 8 文字ハッシュで確保 | — |
| `kv-library-${env}-${take(..., 5)}` | 最大 22 文字 | env 名が長い場合にリスクが残る |
| 固定名 `kv-library-prod` | シンプルだが 14 文字 | グローバル一意ではなく他環境と衝突する可能性がある |

#### 結果・影響

- Azure の 24 文字制限を確実に満たす
- Key Vault 名に `library` が含まれなくなるため、Azure タグ（`env`, `project`）で補完する

#### 関連ドキュメント

`infra/modules/keyvault.bicep`

---

## ADR-013

### 必要な Azure リソースプロバイダーセットを確定

**ステータス**: accepted | **日付**: 2026-05-29 | **関連 ADR**: ADR-008

#### コンテキスト

`az deployment sub create` を実行したところ `Microsoft.AlertsManagement` が未登録でデプロイに失敗した。
全 Bicep ファイルのリソースタイプを網羅的に抽出し、必要なプロバイダーセットを確定する必要があった。

#### 決定内容

**以下の 7 プロバイダーを必須要件として確定する。当初リストに含まれていた `Microsoft.DBforMySQL` は実際には使用していないため削除し、`Microsoft.OperationalInsights`（Log Analytics）を追加する。**

| プロバイダー | 用途 |
|-------------|------|
| `Microsoft.AlertsManagement` | Application Insights Smart Detection アラートルール |
| `Microsoft.Insights` | Application Insights / Monitor / 自動スケール |
| `Microsoft.OperationalInsights` | Log Analytics ワークスペース |
| `Microsoft.KeyVault` | Key Vault |
| `Microsoft.Compute` | VMSS / VM |
| `Microsoft.Network` | VNet / LB / Application Gateway / Firewall |
| `Microsoft.Storage` | ストレージアカウント |

#### 検討した代替案

該当なし（実際のデプロイエラーと Bicep ファイル全体のリソースタイプ抽出により確定）。

#### 結果・影響

- 初回デプロイ前にプロバイダー登録を行うことでデプロイ失敗を防止できる
- `Microsoft.DBforMySQL` は MySQL を使用しないため不要。PostgreSQL は VM 上で直接動作させる

#### 関連ドキュメント

`deploy-guide.md` セクション 4.1.1、`specs/001-library-book-search/research.md` セクション 7

---

## ADR-014

### NSG を AGW サブネット用とフロントエンドサブネット用に分離

**ステータス**: accepted | **日付**: 2026-05-30 | **関連 ADR**: ADR-007

#### コンテキスト

`nsg-frontend-${env}` を `snet-appgateway`（Application Gateway）と `snet-frontend`（VMSS）の両サブネットに適用していた。  
そのため以下の問題が発生していた：
- AGW V2 の管理ポート（65200-65535, GatewayManager）がフロントエンド VMSS にも開放される（最小権限違反）
- インターネット向け HTTP/HTTPS（port 80/443）がフロントエンド VMSS に直接適用され、AGW を経由しない直接アクセスが理論上可能

#### 決定内容

**NSG を以下の 2 つに分離する。**

| NSG | 適用サブネット | 許可ルール |
|-----|--------------|----------|
| `nsg-appgateway-${env}` | `snet-appgateway` | HTTP(80)・HTTPS(443)・AGW管理(65200-65535/GatewayManager)・AzureLoadBalancer |
| `nsg-frontend-${env}` | `snet-frontend` | AGW サブネット(10.1.3.0/24)からの port 80 のみ・AzureLoadBalancer |

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| NSG 分離（採用） | 各サブネットの役割に応じた最小権限 NSG | — |
| 共有 NSG のまま維持 | 設定シンプル | フロントエンド VMSS にインターネット直接アクセス許可ルールが残り最小権限原則に違反 |

#### 結果・影響

- フロントエンド VMSS へのアクセスは AGW サブネット（10.1.3.0/24）経由のみに制限される
- AGW 管理ポートはフロントエンド VMSS に到達しない
- NSG リソース数は 3 → 4 に増加（フロント・バックエンド・DB・AGW）

#### 関連ドキュメント

`infra/modules/spoke-network.bicep`、`specs/001-library-book-search/tasks.md` T070

---

## ADR-015

### cloud-init の Azure CLI を廃止し IMDS 直接 curl に変更

**ステータス**: accepted | **日付**: 2026-05-30 | **関連 ADR**: ADR-008

#### コンテキスト

フロントエンド VMSS の `frontend-cloud-init.yml` で以下の方式を採用していた：
1. `packages:` ブロックで `nginx`・`gnupg`・`apt-transport-https` をインストール
2. `runcmd:` で Azure CLI（`curl -sL https://aka.ms/InstallAzureCLIDeb | bash`）をインストール
3. `az login --identity` でマネージド ID 認証後、`az storage blob download` でアーティファクト取得

VMSS インスタンスの cloud-init ログを確認したところ：
- `packages:` ブロックでの nginx インストールが apt ロック（unattended-upgrades との競合）で失敗
- `az login --identity` が 30 回すべてタイムアウト（マネージド ID の RBAC 伝播に最大 15 分かかるが、cloud-init はインスタンス起動直後に実行される）
- 結果: nginx が起動せず、AGW バックエンドヘルスチェックが全インスタンス `Unhealthy`

#### 決定内容

**Azure CLI を完全に削除し、IMDS（Instance Metadata Service）エンドポイントへの直接 curl でマネージド ID トークンを取得する方式に変更する。**

主な変更点：
- `packages:` から nginx を削除し `runcmd:` で apt ロック待ちリトライ付きインストールに変更
- Azure CLI インストールを削除
- ストレージ認証を `az storage blob download` → IMDS curl + curl PUT（ストレージ REST API 直接呼び出し）に変更

```yaml
# IMDS でトークン取得
TOKEN=$(curl -sf \
  -H "Metadata: true" \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https%3A%2F%2Fstorage.azure.com%2F" \
  | python3 -c "import sys,json; print(json.load(sys.stdin).get('access_token',''))")

# Blob Storage から直接ダウンロード
curl -sf \
  -H "Authorization: Bearer $TOKEN" \
  -H "x-ms-version: 2020-04-08" \
  "https://<storage>.blob.core.windows.net/frontend-artifacts/frontend.tar.gz" \
  -o /tmp/frontend.tar.gz
```

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| IMDS 直接 curl（採用） | 依存関係ゼロ、VM 起動直後から利用可能 | — |
| Azure CLI（既存） | az コマンドで直感的 | インストールに数分かかる、RBAC 伝播前に実行されると全試行失敗 |
| SAS URL 埋め込み | Azure CLI 不要 | 有効期限管理が必要、SAS が Bicep テンプレート経由で VMSS に渡るためシークレット漏洩リスク |
| VM Extension（CustomScript） | インフラと分離できる | cloud-init との実行順序制御が複雑。cloud-init で完結させる方がシンプル |

#### 結果・影響

- Azure CLI のインストール（約 2〜3 分）が不要になり、cloud-init 完了時間が大幅に短縮される
- python3 のみに依存（Ubuntu 22.04 標準搭載）
- RBAC の伝播待ちは引き続き必要だが、IMDS トークン取得の試行コストが低く 30 回リトライが実質的に機能する

#### 関連ドキュメント

`infra/scripts/frontend-cloud-init.yml`、`specs/001-library-book-search/tasks.md` T071

---

## ADR-016

### AGW TLS 終端に UserAssigned Managed Identity + Key Vault 証明書参照を採用

**ステータス**: accepted | **日付**: 2026-06-05 | **関連 ADR**: ADR-005、ADR-008

#### コンテキスト

FR-010（TLS 必須）を満たすため Application Gateway への HTTPS 実装を行った。
AGW が Key Vault に格納した TLS 証明書（PFX）を参照するには Managed Identity が必要だが、
当初の Bicep 設計（ADR-005 / ADR-008 策定時）では MI の種類と必要性が明記されていなかった。

実装時に以下の制約が判明した：
- AGW の `sslCertificates[].properties.keyVaultSecretId` は **UserAssigned Managed Identity のみ対応**
  （SystemAssigned MI では Key Vault 証明書参照が不可能）
- `keyvault-roles.bicep` が存在せず、AGW MI と バックエンド VMSS に Key Vault Secrets User ロールを付与するモジュールがなかった

#### 決定内容

**Application Gateway の TLS 証明書参照に UserAssigned Managed Identity（`id-agw-${env}`）を採用し、`keyvault-roles.bicep` モジュールでロール割り当てを管理する。**

主な変更内容：

| 変更対象 | 変更内容 |
|---------|---------|
| `frontend-vmss.bicep` | `id-agw-${env}` UserAssigned MI リソースを追加。AGW に `identity` ブロックで結紐け |
| `frontend-vmss.bicep` | `sslCertificates`（Key Vault 参照）・`httpsListener`（port 443）・`redirectConfigurations`（HTTP→HTTPS 永久リダイレクト）を追加 |
| `keyvault-roles.bicep` | 新規作成。AGW UserAssigned MI + バックエンド VMSS SystemAssigned MI → `Key Vault Secrets User` ロール割り当てを定義 |
| `main.bicep` | `kvRoles` モジュール追加。`frontendVmss` モジュールに `tlsCertSecretId` パラメーター追加 |

TLS 証明書は Key Vault に `agw-tls-cert` として格納。バージョンなし URI（`https://<kv-name>.vault.azure.net/secrets/agw-tls-cert`）で参照することで証明書更新時の Bicep 変更不要を実現。KV 名は `az keyvault list -g rg-library-vmss-prod --query "[0].name" -o tsv` で取得する。

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| UserAssigned MI + Key Vault 証明書（採用） | 証明書更新が KV 側のみで完結、Bicep 変更不要 | — |
| SystemAssigned MI | Bicep がシンプル | AGW の `keyVaultSecretId` 参照は UA MI のみ対応（Azure 仕様制限） |
| PFX を Bicep パラメーターで直接渡す | KV 不要 | PFX の base64 文字列を Bicep パラメーターに含める必要があり、秘密情報管理の観点で不適切 |
| AGW 上で証明書を直接管理（Key Vault なし） | シンプル | 証明書更新のたびに Bicep 再デプロイが必要。Key Vault による一元管理が望ましい |

#### 結果・影響

- HTTP（port 80）アクセスは HTTPS（port 443）へ永久リダイレクト（FR-010 完全準拠）
- 証明書更新は Key Vault のみで完結し Bicep 変更不要（バージョンなし URI 参照による）
- `keyvault-roles.bicep` の追加により Key Vault RBAC の管理が明示化される
- デプロイ後 Key Vault のネットワーク ACL が `defaultAction: Deny` になるため、ローカル PC からの CLI 直接アクセスには IP ルールの追加が必要

#### 関連ドキュメント

`infra/modules/frontend-vmss.bicep`、`infra/modules/keyvault-roles.bicep`、`infra/main.bicep`、`specs/001-library-book-search/tasks.md` FB-004

---

## ADR-017

### SRE Agent を図書館システムとは別 RG（`rg-sre-shared-prod` / `eastus`）に配置

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-001

#### コンテキスト

フィーチャー `002-aiops-sre-agent-demo` で Azure SRE Agent を導入するにあたり、デプロイ先のリソースグループとリージョンを決定する必要があった。

既存の図書館書籍検索システムは `rg-library-vmss-prod`（Japan East）で稼働しているが、Azure SRE Agent は 2026-06-11 時点で Japan East リージョンをサポートしていない（GA リージョンは `eastus`・`westus2`・`westeurope` 等）。

また SRE Agent はデモ環境固有のリソースであり、本番インフラ（図書館システム）とライフサイクルを分けて管理することが望ましい。

#### 決定内容

**SRE Agent を専用リソースグループ `rg-sre-shared-prod`（`eastus` リージョン）に配置する。**

- 監視対象は `rg-library-vmss-prod`（Japan East）のままクロス RG / クロスリージョン監視として構成する
- SRE Agent リソースは `infra/modules/sre-agent.bicep` で定義し、`rg-sre-shared-prod` スコープでデプロイする
- デモ終了後は `az group delete --name rg-sre-shared-prod` で SRE Agent 関連リソースのみを一括削除できる

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| `rg-sre-shared-prod` / `eastus`（採用） | SRE Agent の GA リージョン。デモリソースを分離管理 | — |
| `rg-library-vmss-prod`（Japan East）に同居 | RG 管理を一元化 | Japan East で SRE Agent が利用不可（Azure サービス制限） |
| Japan East の代替リージョン（japanwest 等） | リージョン近接性 | SRE Agent の GA リージョン一覧に含まれていない |

#### 結果・影響

- SRE Agent のデプロイ・削除が既存図書館インフラに影響しない
- `rg-library-vmss-prod` の監視は Azure のクロス RG / クロスリージョン監視機能でカバーされる（ADR-018 参照）
- デプロイスクリプトは最初に `rg-sre-shared-prod` を作成してから SRE Agent をデプロイする 2 ステップ構成になる

#### 関連ドキュメント

`infra/modules/sre-agent.bicep`、`specs/002-aiops-sre-agent-demo/plan.md`、[aiops-deploy-guide.md](../../aiops-deploy-guide.md) §3.3

---

## ADR-018

### SRE Agent の監視対象 RG へのクロス RG RBAC に組み込みロール 4 種を採用

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-017

#### コンテキスト

ADR-017 で決定した通り、SRE Agent は `rg-sre-shared-prod`（eastus）に配置されるが、監視対象は `rg-library-vmss-prod`（Japan East）にある。SRE Agent の Managed Identity がクロス RG でリソースを参照・操作するには適切な RBAC ロール割り当てが必要。

SRE Agent が必要とする権限は大きく 3 種類: ①監視データの読み取り（ログ・メトリクス）、②リソース一覧・状態参照、③インシデント自動修復（VM/VMSS 操作）。加えて Key Vault シークレット参照（接続文字列等）が必要になる場合がある。

カスタムロールで必要最小権限を定義することも検討したが、デモ環境での管理オーバーヘッドを考慮した。

#### 決定内容

**SRE Agent マネージドアイデンティティに対して以下の組み込みロール 4 種を付与する。**

| ロール | スコープ | 付与理由 |
|-------|---------|---------|
| Monitoring Reader | `rg-library-vmss-prod`（RG） | Log Analytics / Application Insights / Azure Monitor データの読み取り |
| Reader | `rg-library-vmss-prod`（RG） | リソース一覧・設定参照（リソース健全性確認用） |
| Virtual Machine Contributor | `rg-library-vmss-prod`（RG） | VM / VMSS のインスタンス操作（インシデント自動修復） |
| Key Vault Secrets User | Key Vault スコープ（個別） | 接続文字列等のシークレット参照 |

ロール割り当ては `infra/modules/sre-agent-rbac.bicep` で管理し、`rg-library-vmss-prod` スコープで実行する。

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| 組み込みロール 4 種（採用） | Azure 標準ロール、メンテナンス不要 | — |
| Contributor（単一ロール） | 設定がシンプル | 過剰権限。書き込み・削除操作まで許可されデモ環境でのリスクが高い |
| カスタムロール（最小権限） | セキュリティ上理想的 | デモ環境向けにカスタムロール定義・管理する工数対効果が低い |
| Owner | 最上位権限 | RBAC 変更まで可能になり不適切 |

#### 結果・影響

- SRE Agent が `rg-library-vmss-prod` のリソースを参照・操作できる（監視・自動修復が有効になる）
- Virtual Machine Contributor により VMSS インスタンスの再起動・停止が自動修復フローで実行できる
- Key Vault Secrets User スコープを個別 KV に限定することで最小権限原則を維持
- `sre-agent-rbac.bicep` の再実行で RBAC 設定をべき等で適用できる

#### 関連ドキュメント

`infra/modules/sre-agent-rbac.bicep`、`specs/002-aiops-sre-agent-demo/contracts/infra.md` §1.2、[aiops-deploy-guide.md](../../aiops-deploy-guide.md) §3.3.4

---

## ADR-019

### Log Analytics Workspace は既存 `law-library-vmss-prod` をそのまま参照（新設なし）

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-003、ADR-017

#### コンテキスト

SRE Agent が監視データを参照する際、Log Analytics Workspace（LAW）のリソース ID をパラメーターとして渡す必要がある。フィーチャー `002-aiops-sre-agent-demo` では SRE Agent 専用の新規 LAW を作成するか、既存の `law-library-vmss-prod` をそのまま参照するかを決定する必要があった。

`law-library-vmss-prod` は ADR-003 でフィーチャー `001-library-book-search` の一部として作成されており、Backend VMSS・DB VM・Application Insights 等のすべての監視データが集約されている。

#### 決定内容

**SRE Agent は既存の `law-library-vmss-prod`（および `appi-library-vmss-prod`）をそのまま参照する。新規 Log Analytics Workspace は作成しない。**

- `sre-agent.bicep` は `logAnalyticsWorkspaceId` と `appInsightsId` をパラメーターとして受け取り、既存リソースの ID を渡す
- デプロイ前に `az monitor log-analytics workspace show` で既存 LAW の ID を取得してスクリプトに渡す

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| 既存 `law-library-vmss-prod` を流用（採用） | リソース重複なし。既存データをそのまま活用 | — |
| SRE Agent 専用 LAW を新規作成 | データ分離が明確 | 重複コスト。既存データが SRE Agent から参照できなくなりデモ効果が低下 |
| Azure Monitor ワークスペース（新形式） | 将来の統合形式 | SRE Agent は既存 LAW を直接参照するため不要 |

#### 結果・影響

- 既存の VMSS ログ・メトリクス・Application Insights データがそのまま SRE Agent から参照可能
- 追加コストなし（既存 LAW への書き込みデータ量は変わらない）
- `rg-sre-shared-prod` 削除後も `law-library-vmss-prod` のデータは `rg-library-vmss-prod` に保持される

#### 関連ドキュメント

`infra/modules/sre-agent.bicep`、`specs/002-aiops-sre-agent-demo/contracts/infra.md` §1.1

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

すべてのルールの通知先は既存の `ag-library-vmss-prod` アクショングループとする。ルール定義は `infra/modules/aiops-alert-rules.bicep` にまとめる。

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| メトリクスごとに個別ルール（採用） | Azure の技術制約に準拠 | — |
| 複数条件ルール（単一ルールで複数メトリクス） | ルール管理がシンプル | DynamicThresholdCriterion は複数条件ルールで使用不可（Azure 仕様制限） |
| Log Analytics アラート（KQL ベース） | 柔軟な条件定義が可能 | デモ目的はメトリクスアラートの動的しきい値機能の可視化のため不適合 |

#### 結果・影響

- 4 本のアラートルールを個別に管理する必要があるが、Bicep モジュールにまとめることで一括デプロイ・削除が可能
- US6 デモで動的アラートのみ発報・静的アラートは発報しない状況を Azure Portal で並べて見せることができる
- 動的しきい値の学習データには 3 日 / 30 サンプル以上（週次パターン検出は 3 週間）が必要なため、デモ日から逆算して早期デプロイが必要

#### 関連ドキュメント

`infra/modules/aiops-alert-rules.bicep`、`specs/002-aiops-sre-agent-demo/research.md` §3、[aiops-deploy-guide.md](../../aiops-deploy-guide.md) §3.4

---

## ADR-021

### 障害注入スコープを `rg-library-vmss-prod` に限定

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-017

#### コンテキスト

フィーチャー `002-aiops-sre-agent-demo` の US1・US2・US3・US6 で Azure Chaos Studio を使って障害（VM 停止・CPU pressure・ネットワーク遅延）を注入する。Chaos Studio のターゲットとして登録できるリソースのスコープを決定する必要があった。

デモ環境では `rg-library-vmss-prod`（図書館システム本体）と `rg-sre-shared-prod`（SRE Agent）の 2 つの RG が存在する。誤って SRE Agent リソースに障害を注入すると、デモ中の監視・対応機能が失われる。

#### 決定内容

**Chaos Studio のターゲット登録・実験定義はすべて `rg-library-vmss-prod` スコープに限定する。**

- `infra/modules/chaos-studio.bicep` はすべてのターゲットとして `rg-library-vmss-prod` 内のリソースのみを指定する
- `scripts/demo-inject-fault.ps1` は `-Scenario` パラメーターで対象を明示し、実行前に確認プロンプトを表示する
- `-DryRun` スイッチで実際の障害注入なしに操作内容を確認できるようにする
- SRE Agent が配置された `rg-sre-shared-prod` は障害注入対象から完全に除外する

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| `rg-library-vmss-prod` 限定（採用） | デモの安全性を確保 | — |
| 全 RG を対象 | 柔軟な障害注入が可能 | SRE Agent への誤注入でデモが成立しなくなるリスクが高い |
| 個別リソース単位でスコープを限定 | 最小権限原則 | Chaos Studio は RG スコープでのターゲット管理が標準的であり、個別指定は管理コストが高い |

#### 結果・影響

- デモ中に SRE Agent が停止するリスクがなく、クローズドループデモの安全性が確保される
- `chaos-studio.bicep` の対象リソース名（`vmss-backend-prod`・`vm-db-primary-prod`）はパラメーターとして渡し、Bicep 内でハードコードしない
- Chaos Studio Contributor ロールは `rg-library-vmss-prod` スコープのみに付与する（ADR-018 参照）

#### 関連ドキュメント

`infra/modules/chaos-studio.bicep`、`scripts/demo-inject-fault.ps1`、`specs/002-aiops-sre-agent-demo/contracts/infra.md` §3.1、[aiops-deploy-guide.md](../../aiops-deploy-guide.md) §3.5

---

## ADR-022

### Teams 通知に SRE Agent ネイティブ Teams コネクタ（OAuth）を採用

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-017

#### コンテキスト

フィーチャー `002-aiops-sre-agent-demo` の US7 で、SRE Agent による日次ヘルスチェック結果を Microsoft Teams チャンネルへ通知する機能が必要。

当初の設計では Logic Apps + Incoming Webhook URL によるメッセージ送信を検討していた。しかし研究フェーズ（`research.md` §6）で Azure SRE Agent がネイティブの Teams コネクタ（Builder > Connectors > Microsoft Teams）を内蔵していることが判明した。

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
| Azure Communication Services | 汎用通知基盤 | Teams に特化した通知に対して過剰なインフラ |

#### 結果・影響

- 追加の Azure リソースゼロ（Logic Apps・Webhook URL シークレット等が不要）
- OAuth 認証により Webhook URL の漏洩リスクがない
- Teams コネクタの接続はポータル GUI 操作のみで完結し、Bicep による自動化は不要
- 接続は SRE Agent のサービスに紐づくため、`rg-sre-shared-prod` 削除後は自動的に無効化される

#### 関連ドキュメント

`specs/002-aiops-sre-agent-demo/research.md` §6、`specs/002-aiops-sre-agent-demo/contracts/infra.md` §4.1、[aiops-deploy-guide.md](../../aiops-deploy-guide.md) §3.6.1

---

## ADR-023

### 日次ヘルスチェックに SRE Agent ネイティブ Scheduled Tasks を採用（Logic Apps 不使用）

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-022

#### コンテキスト

フィーチャー `002-aiops-sre-agent-demo` の US7「日次ヘルスチェック自動実行」を実装するため、定期実行のトリガー機能が必要。

当初は Logic Apps の Recurrence トリガーを使って SRE Agent API を呼び出す構成を検討していた。しかし研究フェーズで SRE Agent が「Scheduled Tasks（スケジュールされたタスク）」機能をネイティブで持つことが確認された（ADR-022 と同一の調査タイミング）。

#### 決定内容

**日次ヘルスチェックは SRE Agent のネイティブ Scheduled Tasks 機能を使用する。Logic Apps は使用しない。**

- SRE Agent ポータル → **Scheduled Tasks** → **New task** で定期タスクを登録
- スケジュール: 毎日 23:00 UTC（= 翌 08:00 JST）
- 実行モード: レビューモードで開始し、動作確認後に自律モードへ切り替え可能
- タスク手順は自然言語テキストで記述（KQL や API 仕様の知識不要）

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| SRE Agent Scheduled Tasks（採用） | 追加リソース不要、自然言語でタスク記述 | — |
| Logic Apps Recurrence + SRE Agent API 呼び出し | 柔軟なスケジュール制御 | Logic Apps の追加コスト・管理。SRE Agent 内に完結できる機能を外部化する必要なし |
| Azure Functions タイマートリガー | コード制御が可能 | デモの趣旨（ノーコード AI 自動化）と乖離 |
| Azure Automation Runbook | Azure 標準の定期実行 | SRE Agent との連携設定が複雑。追加リソースが必要 |

#### 結果・影響

- 追加の Azure リソースゼロ（Logic Apps・Azure Functions・Automation Account 等が不要）
- タスク手順を自然言語で記述できるためメンテナンスコストが低い
- SRE Agent ポータルからタスクの実行履歴・結果をそのまま確認できる
- `rg-sre-shared-prod` 削除後はタスクも自動的に削除される

#### 関連ドキュメント

`specs/002-aiops-sre-agent-demo/research.md` §6、`specs/002-aiops-sre-agent-demo/contracts/infra.md` §4.2、[aiops-deploy-guide.md](../../aiops-deploy-guide.md) §3.6.2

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
| 単一スクリプト + PATTERN 環境変数 | ファイル数が少ない | `PATTERN=spike` での誤実行で学習データが汚染されるリスク。CI/cron 設定時に間違えやすい |
| 単一スクリプト + CLI 引数 | 引数で明示的に区別 | 環境変数の cron 設定では引数が省略されやすく誤実行リスクが残る |

#### 結果・影響

- 学習データ蓄積の cron ジョブに `demo-warmup-load.sh` のみを登録することで、デモ当日の `demo-spike-load.sh` 誤実行リスクがゼロになる
- 各スクリプトの目的がファイル名から自明になり、手順書（aiops-deploy-guide.md）の可読性が向上する
- 両スクリプトの共通インターフェース（環境変数）により、個別の RPS 調整が容易

#### 関連ドキュメント

`scripts/demo-warmup-load.sh`、`scripts/demo-spike-load.sh`、`specs/002-aiops-sre-agent-demo/contracts/infra.md` §3.2・§3.3、[aiops-deploy-guide.md](../../aiops-deploy-guide.md) §3.7・§4.1

---

## ADR-025

### VMSS 標準オートスケーリングルール（CPU > 70% / 5 分 / +1 インスタンス）を US8 デモ用に設定

**ステータス**: accepted | **日付**: 2026-06-11 | **関連 ADR**: ADR-007、ADR-024

#### コンテキスト

フィーチャー `002-aiops-sre-agent-demo` の US8「横断 E2E クローズドループ」デモでは、高負荷注入 → CPU アラート発報 → **VMSS が自動スケールアウト** → CPU 正常化 → SRE Agent インシデント解消、という一連の自動連携をリアルタイムで見せる必要がある。

`vmss-backend-prod` の既存オートスケール設定ではデモに適切なしきい値・冷却時間が設定されているか不明であり、デモ時間内（10 分以内）にスケールアウトが発動することを保証する必要があった。

US4 で検討した「予測オートスケーリング」（`predictive-autoscale.bicep`）は 7 日以上の学習データが必要なため、US8 MVP のタイミングでは利用できない。US8 は標準オートスケーリング（リアクティブ型）で実現する。

#### 決定内容

**US8 デモ用に以下の標準オートスケーリングルールを `vmss-backend-prod` に設定する。**

| 設定項目 | 値 | 設定理由 |
|---------|----|---------|
| スケールアウト条件 | Percentage CPU > 70% | `demo-spike-load.sh`（RPS=200）実行時に確実に超過できるしきい値 |
| 評価期間 | 5 分 | Azure Monitor の動的しきい値アラート発報タイミング（5 分評価）に合わせる |
| スケールアウト量 | +1 インスタンス | デモ時間内で効果が目に見える最小変化量 |
| スケールイン条件 | Percentage CPU < 30% を 10 分持続 | 負荷注入停止後に自然に元の台数に戻ることを確認するため |
| 最小インスタンス数 | 2 | 既存設定を維持 |
| 最大インスタンス数 | 6 | デモ中に上限に達してスケールアウト停止しないよう余裕を持たせる |

設定は `infra/deploy-phase3-aiops.ps1` 内の `az monitor autoscale create` / `az monitor autoscale rule create` コマンドで適用する。

#### 検討した代替案

| 案 | 概要 | 不採用理由 |
|----|------|----------|
| CPU > 70% / 5 分 / +1（採用） | デモ 10 分以内での発動が確実 | — |
| CPU > 80% | 既存設定の一般的なしきい値 | `demo-spike-load.sh` でしきい値到達に時間がかかりデモ時間内（10 分）に収まらない可能性 |
| CPU > 70% / 1 分 | より速いスケールアウト | 瞬間的な CPU スパイクでも発動してしまい、デモの「AI が検知→判断→対応」という流れが見えにくくなる |
| 予測オートスケーリング（US4 設定）を US8 にも使用 | 単一設定で US4・US8 両対応 | 7 日以上の学習データが必要。US8 MVP のタイミングでは利用不可 |

#### 結果・影響

- US8 デモで `demo-spike-load.sh` 実行から 5〜7 分以内にスケールアウトが発動し、10 分以内にクローズドループが完結できる
- スケールイン条件（CPU < 30% / 10 分）により、デモ後に台数が自然に元に戻ることも観客に見せられる
- `az monitor autoscale create` はべき等なため、再実行しても設定が重複しない
- US4（予測オートスケーリング）が有効化された後は、標準ルールと予測ルールが共存する（標準ルールはフォールバックとして残る）

#### 関連ドキュメント

`infra/deploy-phase3-aiops.ps1`、`specs/002-aiops-sre-agent-demo/contracts/infra.md` §3.1、[aiops-deploy-guide.md](../../aiops-deploy-guide.md) §3.4.3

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

---

<!-- ADR-027〜033: フィーチャー 003（ユーザーロールと貸出履歴管理）の決定。ADR-001〜016（001）を前提とする。 -->

## ADR-027

### ロールを `users.role` 列で保持（専用テーブルを設けない）

**ステータス**: accepted | **日付**: 2026-08-17

#### コンテキスト

一般ユーザーと管理者ユーザーを区別する必要がある。ロールは USER／ADMIN の 2 段階のみ。

#### 決定

`users` に `role VARCHAR(20)`（CHECK `IN ('USER','ADMIN')`, DEFAULT `'USER'`）を追加する。正規化された Role／権限テーブルは設けない。

#### 結果

- 単純な CHECK 制約で整合性を担保。既存 user01〜10 は DEFAULT で USER。
- 複数ロール付与や細粒度権限が必要になった場合は再設計が必要（現スコープ外）。

---

## ADR-028

### 認可情報を JWT の role クレームで伝搬

**ステータス**: accepted | **日付**: 2026-08-17

#### コンテキスト

001 はステートレス JWT 認証を採用済み。ロール判定のたびに DB を参照するのは避けたい。

#### 決定

ログイン時発行の JWT に `role` クレームを含め、`JwtAuthFilter` で `ROLE_USER` / `ROLE_ADMIN` の権限を `SecurityContext` に設定する。

#### 結果

- DB 参照なしでロールを判定でき、スケーラビリティを維持。
- ロール変更はトークン再発行（再ログイン）まで反映されない（本スコープでは許容）。

---

## ADR-029

### 認可の強制に SecurityConfig パスベース認可を採用

**ステータス**: accepted | **日付**: 2026-08-17

#### コンテキスト

管理者専用 API（蔵書追加・他ユーザー履歴）へのアクセスをサーバー側で強制する必要がある。

#### 決定

`SecurityConfig.authorizeHttpRequests` でパス単位に `hasRole('ADMIN')` を指定する。`@PreAuthorize`（メソッドセキュリティ）は併用しない。

#### 結果

- 認可ルールが 1 箇所に集約され見通しが良い。既存設定への追加が最小。
- パスで分離できないきめ細かい認可には不向き（現スコープでは不要）。

---

## ADR-030

### `loans` は `collection_id` を参照

**ステータス**: accepted | **日付**: 2026-08-17

#### コンテキスト

貸出は「どの図書館のどの書籍か」を特定する必要がある。`collections` が図書館×書籍を一意に表す。

#### 決定

`loans` は `book_id` + `library_id` を個別に持たず、`collections.collection_id` を FK 参照する。表示用のタイトル・図書館名は JOIN で取得する。

#### 結果

- 重複情報を避け、整合性リスクを低減。
- 表示クエリで JOIN が必要（JPA のリレーションで対応）。

---

## ADR-031

### フロントエンド UI に MUI（デフォルト Material テーマ）を採用

**ステータス**: accepted | **日付**: 2026-08-17

#### コンテキスト

デザイン方針としてマテリアルデザインへの準拠が求められた（NFR-001）。既存フロントは素の React + インラインスタイル。

#### 決定

`@mui/material` + `@emotion` + `@mui/icons-material` を導入し、デフォルトの Material テーマを使用。共通 `Layout`（AppBar ナビゲーション）で全ページを統一する。

#### 結果

- マテリアルデザイン準拠を実績あるライブラリで低工数に実現。
- 既存 3 ページ（ログイン・検索・詳細）も MUI へ移行し UI を統一。
- 配色カスタマイズは将来必要時に対応（現状デフォルト）。

---

## ADR-032

### 貸出履歴はシードデータで提供（貸出/返却操作はスコープ外）

**ステータス**: accepted | **日付**: 2026-08-17

#### コンテキスト

要求は貸出履歴の「閲覧」。貸出・返却フローは要求範囲外。001 も固定データ方針。

#### 決定

`loans` は V004 シードで用意し、貸出・返却・`is_available` 更新の操作は実装しない。

#### 結果

- スコープを閲覧に限定でき実装がシンプル。
- 実運用の貸出フローが必要になれば別フィーチャーで対応する。

---

## ADR-033

### 予約を機能実装し `reservations` テーブルで状態管理する

**ステータス**: accepted | **日付**: 2026-08-17

#### コンテキスト

追加要件として、一般ユーザーの予約作成・キャンセルと管理者による予約管理が必要になった。貸出履歴（閲覧のみ）とは異なり、予約は実際の書き込み操作を伴う。

#### 決定

- `reservations` テーブルを新設し、`collection_id`（任意の蔵書）を参照する。`status` を PENDING/READY/CANCELLED/COMPLETED で管理する。
- 一般ユーザーは作成・自身のキャンセル・自身の一覧閲覧、管理者は全件閲覧・状態変更。認可は 001/003 と同じく SecurityConfig パスベース（全件閲覧・状態変更を ADMIN）＋サービス層の所有権チェック（キャンセル）で強制。
- 同一利用者×同一蔵書のアクティブ予約重複を部分ユニークインデックス（`WHERE status IN ('PENDING','READY')`）で防止し、サービスで 409 を返す。

#### 代替案

- 予約を `loans` に統合 → 状態モデルが異なり責務が混在する。却下。
- 予約を貸出可能（`is_available=false`）の蔵書のみに限定 → ユーザーの選択で「任意の蔵書」となったため採用せず。

#### 結果

- 予約の作成・キャンセル・管理を一貫した状態モデルで提供。
- `is_available` との自動連携は行わず（スコープ外）、予約と貸出は独立して扱う。
