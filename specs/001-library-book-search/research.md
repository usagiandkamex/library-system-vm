# リサーチ結果: サンプル市図書館書籍検索システム

**対象フィーチャー**: 001-library-book-search  
**作成日**: 2026-05-29

---

## 1. インフラ構成 — VMSS 適用範囲

**決定**: フロントエンド・バックエンドに Azure VMSS を採用。DB 層は VMSS ではなく 2台の独立 VM（primary + replica）を採用する。

**理由**:
- VMSS はステートレスワークロード向けに設計されており、フロントエンド（nginx）・バックエンド（Spring Boot）には適合する。
- PostgreSQL は永続ストレージを必要とするステートフルな DB であり、VMSS のスケールイン時にデータ損失リスクが生じる。DB には VMSS は不適切。
- DB の冗長性は VMSS ではなく、primary + replica の 2VM 構成と pg_auto_failover による自動フェイルオーバーで実現する。これにより「1台停止してもサービス継続」の要件（FR-007）を満たす。

**却下した代替案**:
- Azure Database for PostgreSQL Flexible Server: マネージドサービスのため VM 上での構築要件に合わない
- DB 層への VMSS 適用: ステートフルデータの消失リスクがあるため不採用

---

## 2. フロントエンドフレームワーク

**決定**: React 18 + TypeScript 5.x（Vite によるビルド）

**理由**:
- 要件は「書籍検索」「認証」の 2 画面程度のシンプルな SPA。Next.js は SSR や静的生成機能が不要のため過剰。
- Vite は軽量なビルドツールで開発体験が良く、VMSS 上の nginx による静的ファイル配信に適合する。
- React Testing Library + Vitest によるテストが充実しており、コンスティテューション原則（テスト駆動）に対応しやすい。

**却下した代替案**:
- Next.js: SSR が不要なため採用しない
- Vue.js: TypeScript 指定のため React が整合的

---

## 3. バックエンドフレームワーク

**決定**: Spring Boot 3.x（Java 21 LTS）

**理由**:
- Java 21 は LTS バージョンで長期サポートが確保されている。
- Spring Boot 3.x は Jakarta EE 10 ベースで Spring Security・Spring Data JPA・JJWT との統合が容易。
- JUnit 5 + Spring Boot Test + Testcontainers による統合テストが充実しており、テスト駆動開発に適合する。
- REST API 開発（Spring Web MVC）、認証（Spring Security + JWT）、DB アクセス（Spring Data JPA + Hibernate）を一貫したエコシステムで実現できる。

**却下した代替案**:
- Quarkus: 採用実績とエコシステムの観点で Spring Boot を優先
- Jakarta EE (Payara/WildFly): 設定複雑度が高く VMSS 環境でのオートスケールに対する対応が煩雑

---

## 4. 認証・セッション管理

**決定**: JWT（JSON Web Token）によるステートレス認証

**理由**:
- VMSS 上の複数バックエンド VM でセッションを共有するためには分散セッションストア（Redis 等）が必要となる。サンプルシステムでは追加コンポーネントを極力減らすため、ステートレスな JWT 認証が適切。
- JWT の署名検証鍵は Azure Key Vault に格納し、セキュリティを確保する。
- エッジケース「複数フロントエンド VM 間のセッション一貫性」（spec.md）は JWT によりスケールアウト時でも一貫性を保てる。

**セキュリティ考慮**:
- パスワードは bcrypt でハッシュ化して保存する
- JWT の有効期限は 1 時間（サンプルシステムのため短め）
- ログイン失敗メッセージは「ID またはパスワードが正しくありません」と統一し、ID の存在確認を防ぐ（SC-005 準拠）
- HTTPS 通信必須（Application Gateway で SSL 終端）

**却下した代替案**:
- Redis + セッション管理: 追加の VM/サービスが必要でシステム複雑度が増加する

---

## 5. ロードバランサー構成

**決定**:
- 外部（インターネット → フロントエンド）: Azure Application Gateway（L7、SSL 終端）
- 内部（フロントエンド → バックエンド VMSS）: Azure Internal Load Balancer（L4）
- 内部（バックエンド → DB）: Azure Internal Load Balancer（DB primary への固定接続。pg_auto_failover が primary を切り替えた際は DNS/ILB ルールを更新）

**理由**:
- Application Gateway は L7 ロードバランサーで SSL 終端・パスベースルーティングが可能。フロントエンドの静的ファイルと API のルーティングを一元管理できる。
- サンプルシステムでは WAF（Web Application Firewall）は任意とするが、Application Gateway は WAF 有効化に対応しており将来的な拡張が容易。

---

## 6. 監視構成

**決定**: Azure Monitor + Log Analytics Workspace + Azure Monitor Agent

**理由**:
- Azure Monitor Agent（AMA）を全 VM にインストールすることで、OS プロセス・アプリケーションログ・カスタムメトリクスを Log Analytics Workspace に収集できる（FR-008 準拠）。
- Application Insights を Spring Boot バックエンドに統合することでアプリケーション層の可観測性を確保する。
- アラートルールは Azure Monitor で設定し、Action Group（メール通知）で異常検知時に通知する。
- すべての監視リソースは Bicep で IaC 化する。

**却下した代替案**:
- Prometheus + Grafana: 追加 VM が必要でサンプルシステムの複雑度が増加する
- Datadog: コスト面と設定複雑度から不採用

---

## 7. Azure インフラ構成（Bicep）

**決定**: Bicep モジュール構成による IaC

**リソース構成**:
| リソース | 用途 |
|---------|------|
| Resource Group | 全リソースのコンテナ |
| Virtual Network + サブネット | フロントエンド・バックエンド・DB・管理の 4 サブネット |
| Network Security Group | 各サブネットのトラフィック制御 |
| Azure Application Gateway | フロントエンド向け外部 L7 LB（SSL 終端） |
| Azure Internal Load Balancer | バックエンド向け内部 L4 LB |
| VMSS（フロントエンド） | Ubuntu 22.04 + nginx、最小 2 台・自動スケール |
| VMSS（バックエンド） | Ubuntu 22.04 + JRE 21、最小 2 台・自動スケール |
| VM（DB primary） | Ubuntu 22.04 + PostgreSQL 16 + pg_auto_failover |
| VM（DB replica） | Ubuntu 22.04 + PostgreSQL 16 + pg_auto_failover |
| Azure Key Vault | JWT 署名鍵・DB パスワード・VMSS 管理パスワードの保管 |
| Log Analytics Workspace | ログ集約 |
| Application Insights | バックエンドアプリ監視 |
| Monitor Action Group | アラート通知（メール） |

**VM サイズ**:
| 層 | VM サイズ | 理由 |
|----|----------|------|
| フロントエンド VMSS | `Standard_D2s_v3` | `Standard_B2s` は Japan East で利用不可（SkuNotAvailable）。`Standard_D2s_v3` は同リージョンで安定提供されており、DB VM でも採用実績あり |
| バックエンド VMSS | `Standard_D2s_v3` | 同上 |
| DB primary/replica VM | `Standard_D2s_v3` | 当初より採用。2vCPU / 8GB RAM で PostgreSQL の運用に十分 |

**VMSS 認証方式**:
- **方式**: ユーザー名（`azureuser`）＋パスワード（ID/PW 認証）
- **理由**: SSH 公開鍵なしで `disablePasswordAuthentication: true` にするとAzure が `InvalidParameter: Authentication using either SSH or by user name and password must be enabled` エラーを返す。本システムはVMSS インスタンスへの直接 SSH 接続を想定せず（cloud-init による自動セットアップ）、ID/PW 認証が最もシンプル。
- **パスワード管理**: `VMSS_ADMIN_PASSWORD` 環境変数で渡し、平文でファイルに記載しない。

**Key Vault 名前制約**:
- Azure Key Vault の名前は **3〜24 文字**の制約がある。
- `kv-library-${env}-${uniqueString(rg().id)}` は最大 29 文字となり制約を超過する。
- **採用パターン**: `kv-${env}-${take(uniqueString(rg().id), 8)}` → 最大 16 文字。

**必要なリソースプロバイダー**:
以下のプロバイダーがサブスクリプションに登録されていること（初回デプロイ前に確認）:

| プロバイダー | 用途 |
|-------------|------|
| `Microsoft.AlertsManagement` | Application Insights Smart Detection アラートルール |
| `Microsoft.Insights` | Application Insights / Monitor / 自動スケール |
| `Microsoft.OperationalInsights` | Log Analytics ワークスペース |
| `Microsoft.KeyVault` | Key Vault |
| `Microsoft.Compute` | VMSS / VM |
| `Microsoft.Network` | VNet / LB / Application Gateway / Firewall |
| `Microsoft.Storage` | ストレージアカウント |

> **注意**: `Microsoft.DBforMySQL` は不要。MySQL は使用せず PostgreSQL を VM 上で直接動作させる。

**Bicep ファイル構成**:
```text
infra/
├── main.bicep                  # エントリーポイント（全モジュールの呼び出し）
├── main.bicepparam             # デプロイパラメーター（dev 環境、Git 管理対象）
├── main.prod.bicepparam        # デプロイパラメーター（prod 環境、.gitignore 対象）
├── storage-bootstrap.bicep    # ストレージ事前作成用（main.bicep とは独立）
└── modules/
    ├── hub-network.bicep       # ハブ VNet・サブネット（AzureFirewallSubnet 等）
    ├── spoke-network.bicep     # スポーク VNet・サブネット・NSG・ハブへのピアリング
    ├── firewall.bicep          # Azure Firewall + ポリシー
    ├── frontend-vmss.bicep     # フロントエンド VMSS + Application Gateway
    ├── backend-vmss.bicep      # バックエンド VMSS + Internal LB
    ├── db-vms.bicep            # DB primary/replica VM + pg_auto_failover
    ├── keyvault.bicep          # Key Vault + シークレット参照
    ├── monitoring.bicep        # Log Analytics + App Insights + アラート
    ├── storage.bicep           # アーティファクト用ストレージアカウント
    └── storage-roles.bicep     # VMSS マネージド ID → ストレージ RBAC
```

---

## 8. テスト戦略

**決定**: コンスティテューション原則に従い、テストを先に作成してからソースコード実装を行う（テスト駆動）。

**フロントエンド**:
- Vitest + React Testing Library によるコンポーネント単体テスト
- MSW（Mock Service Worker）による API モックを使った統合テスト

**バックエンド**:
- JUnit 5 + Mockito による単体テスト（Service 層）
- Spring Boot Test + Testcontainers（PostgreSQL コンテナ）による統合テスト（Controller 層・Repository 層）

**インフラ**:
- `az bicep build` によるコンパイル検証
- `az deployment group what-if` による事前検証（実環境へのデプロイ前）

**テスト実行順序（コンスティテューション準拠）**:
1. 基本設計・詳細設計ドキュメント確定
2. テストコード作成（実装前）
3. テスト実行 → 全テスト失敗を確認（Red）
4. ソースコード実装
5. テスト再実行 → 全テスト通過を確認（Green）

---

## 9. ネットワークトポロジー — ハブスポーク + Azure Firewall

**決定**: ハブスポーク構成を採用。ハブ VNet に Azure Firewall を配置し、スポーク VNet にアプリケーションリソースを配置する。

**理由**:
- Azure 基盤の将来的拡大（別システムのスポーク追加等）を見据え、ファイアウォールをハブに集中配置するハブスポーク構成が適切。
- Azure Firewall をハブに配置することで、将来追加スポークからのトラフィックも同一の FW ポリシーで統制できる。
- 現時点のポリシー: HTTPS（443/tcp）のインバウンドを許可。その他のインバウンドトラフィックは拒否。
- UDR（ユーザー定義ルート）をスポークサブネットに適用し、インターネット宛とのトラフィックをハブのファイアウォール経由に強制する。

**VNet 構成**:
```
ハブ VNet (hub-vnet)
├── AzureFirewallSubnet       # Azure Firewall 専用（/26 以上必須）
└── AzureFirewallManagementSubnet  # Azure Firewall 管理（Standard SKU 必須）

スポーク VNet (spoke-vnet)  ←─ VNet ピアリング ─→ hub-vnet
├── frontend-subnet           # フロントエンド VMSS + Application Gateway
├── backend-subnet            # バックエンド VMSS
└── db-subnet                 # DB primary/replica VM
```

**Azure Firewall SKU**: Standard（サンプルシステムのためコスト最小化を优先。Premium は将来の設計変更で対応）

**却下した代替案**:
- NSG のみで対応: L4 水準の制御のみでアプリケーション層のフィルタリングが不可能。将来拡張時のセキュリティ要件に対応できない
- 履平スポーク構成: 将来のスポーク追加時にファイアウォールを各 VNet に追加展開する必要があり運用コストが增大する

| 項目 | 解決内容 |
|------|---------|
| フロントエンドフレームワーク | React 18 + TypeScript 5.x (Vite) |
| バックエンドフレームワーク | Spring Boot 3.x (Java 21 LTS) |
| DB HA 構成 | PostgreSQL 16 + pg_auto_failover (2VM) |
| VMSS の DB 適用可否 | DB 層は VMSS 非適用（独立 2VM 構成）、フロントエンド・バックエンドは VMSS 採用 |
| セッション管理 | JWT（ステートレス）、鍵は Azure Key Vault |
| ロードバランサー | 外部: Application Gateway、内部: Internal LB |
| 監視ツール | Azure Monitor + Log Analytics + Application Insights |
| インフラ IaC | Azure Bicep（モジュール構成） |
| Azureリージョン | Japan East（ユーザーメモリより：日本国内単一リージョン） |
| テスト戦略 | テスト先行実装（JUnit 5 / Vitest）、Testcontainers 使用 || ネットワークトポロジー | ハブスポーク構成（hub-vnet + spoke-vnet） |
| ファイアウォール | Azure Firewall Standard（ハブ VNet 内 AzureFirewallSubnet）、HTTPS インバウンド許可 |