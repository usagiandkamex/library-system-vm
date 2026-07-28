# アーキテクチャ決定記録（ADR）— 001-library-book-search

本ファイルはフィーチャー `001-library-book-search`（サンプル市図書館書籍検索システム）に関するアーキテクチャ決定を管理する。
新規決定を追記する際は末尾に追加し、連番を振ること。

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

TLS 証明書は Key Vault に `agw-tls-cert` として格納。バージョンなし URI（`https://kv-prod-xxxxxxxx.vault.azure.net/secrets/agw-tls-cert`）で参照することで証明書更新時の Bicep 変更不要を実現。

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
