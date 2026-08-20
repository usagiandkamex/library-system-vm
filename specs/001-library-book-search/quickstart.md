# クイックスタート: サンプル市図書館書籍検索システム

**対象フィーチャー**: 001-library-book-search  
**作成日**: 2026-05-29

---

## 前提条件

ローカル開発環境に以下のツールをインストールする。

| ツール | バージョン | 用途 |
|-------|---------|------|
| Java (JDK) | 21 LTS | バックエンド開発・ビルド |
| Maven | 3.9.x 以上 | バックエンドビルドツール |
| Node.js | 20 LTS 以上 | フロントエンド開発 |
| npm | 10.x 以上 | フロントエンドパッケージ管理 |
| Docker Desktop | 最新安定版 | Testcontainers による統合テスト |
| Azure CLI | 2.60.0 以上 | Azure リソース操作 |
| Bicep CLI | 0.28.0 以上 | Bicep ビルド・デプロイ（`az bicep install` で導入） |
| PostgreSQL クライアント | 16.x | ローカル DB 接続・確認（任意） |

> **Azure 前提条件**: デプロイ作業を開始する前に、対象 Azure サブスクリプション（subscriptionId は `az account show --query id -o tsv` で確認）に対する **Owner ロール**が付与されていることを確認すること。

---

## リポジトリのクローン

```bash
git clone <repository-url>
cd library-system-vm
```

---

## バックエンド開発

### ローカル起動（テスト用 PostgreSQL は Docker で起動）

```bash
# 1. ローカル用 PostgreSQL コンテナを起動
docker run -d \
  --name library-postgres \
  -e POSTGRES_DB=librarydb \
  -e POSTGRES_USER=libraryuser \
  -e POSTGRES_PASSWORD=localpassword \
  -p 5432:5432 \
  postgres:16

# 2. バックエンドディレクトリへ移動
cd backend

# 3. アプリケーション設定（環境変数またはローカル設定ファイル）
export DB_URL=jdbc:postgresql://localhost:5432/librarydb
export DB_USERNAME=libraryuser
export DB_PASSWORD=localpassword
export JWT_SECRET=local-dev-secret-key-32-chars-min

# 4. 起動
mvn spring-boot:run
```

バックエンドは `http://localhost:8080` で起動する。  
Flyway により `db/migrations/` 配下のマイグレーションが自動実行される。

### バックエンドテスト実行

> **コンスティテューション準拠**: テストは必ずソースコード実装の前に作成・実行する。

```bash
cd backend

# 単体テスト + 統合テスト（Testcontainers が PostgreSQL コンテナを自動起動）
mvn test

# 特定テストクラスのみ実行
mvn test -Dtest=BookServiceTest

# カバレッジレポート生成（target/site/jacoco/index.html）
mvn verify
```

---

## フロントエンド開発

### ローカル起動

```bash
# 1. フロントエンドディレクトリへ移動
cd frontend

# 2. 依存パッケージをインストール
npm install

# 3. 環境変数設定（バックエンド URL）
# .env.local ファイルを作成
echo "VITE_API_BASE_URL=http://localhost:8080" > .env.local

# 4. 開発サーバー起動（ホットリロード対応）
npm run dev
```

フロントエンドは `http://localhost:5173` で起動する。

### フロントエンドテスト実行

> **コンスティテューション準拠**: テストは必ずソースコード実装の前に作成・実行する。

```bash
cd frontend

# テスト実行（Vitest）
npm test

# ウォッチモードで実行
npm run test:watch

# カバレッジレポート生成
npm run test:coverage
```

---

## インフラ（Azure Bicep）

### 前提条件の確認

```bash
# Azure CLI でサブスクリプションを確認
az account show

# 対象サブスクリプションにスイッチ（<YOUR_SUBSCRIPTION_ID> を対象 ID に置き換える）
az account set --subscription <YOUR_SUBSCRIPTION_ID>

# Bicep CLI のインストール（未インストールの場合）
az bicep install

# Bicep バージョン確認
az bicep version
```

### Bicep のビルド検証

```bash
cd infra

# main.bicep のコンパイル検証（ARM テンプレートへの変換）
az bicep build --file main.bicep

# 全モジュールのコンパイル検証
az bicep build --file modules/hub-network.bicep
az bicep build --file modules/firewall.bicep
az bicep build --file modules/spoke-network.bicep
az bicep build --file modules/frontend-vmss.bicep
az bicep build --file modules/backend-vmss.bicep
az bicep build --file modules/db-vms.bicep
az bicep build --file modules/keyvault.bicep
az bicep build --file modules/monitoring.bicep
az bicep build --file modules/storage.bicep
az bicep build --file modules/storage-roles.bicep
```

### デプロイ前検証（What-If）

```powershell
cd infra

# What-If 実行（実際のデプロイなし）
az deployment sub what-if `
  --location japaneast `
  --template-file main.bicep `
  --parameters main.bicepparam
```

### 本番デプロイ

> **注意**: `targetScope = 'subscription'` のため `az deployment sub create` を使用する。
> リソースグループは Bicep テンプレートが自動作成するため事前に手動作成する必要はない。

```powershell
# シークレットおよび VMSS 認証情報を環境変数に設定
$env:JWT_SIGNING_KEY      = '<256bit以上のランダム文字列>'
$env:DB_ADMIN_PASSWORD    = '<DB管理ユーザーパスワード>'
$env:VMSS_ADMIN_PASSWORD  = '<VMSS管理ユーザーパスワード（12文字以上、大文字/小文字/数字/記号を含む）>'

# 初回デプロイ前にリソースプロバイダー登録済マを確認（deploy-guide.md セクション 4.1.1 参照）

cd infra
az deployment sub create `
  --location japaneast `
  --template-file main.bicep `
  --parameters main.bicepparam `
  --name "library-deploy-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
```

**prod 環境の場合**: `main.bicepparam` の代わりに `main.prod.bicepparam` を指定する。`main.prod.bicepparam` は `.gitignore` 対象。

---

## DB マイグレーション（手動実行が必要な場合）

Flyway はバックエンド起動時に自動実行されるが、単独で実行する場合：

```bash
cd backend
mvn flyway:migrate -Dflyway.url=jdbc:postgresql://localhost:5432/librarydb \
  -Dflyway.user=libraryuser \
  -Dflyway.password=localpassword
```

---

## ディレクトリ構成確認

```
library-system-vm/
├── .github/                    # GitHub 設定・Copilot 指示
├── .specify/                   # Spec Kit 設定
├── docs/
│   └── adr/
│       └── ADR.md              # アーキテクチャ決定記録（ADR-001〜ADR-013）
├── infra/                      # Azure Bicep（インフラ IaC）
│   ├── main.bicep              # エントリーポイント（targetScope = 'subscription'）
│   ├── main.bicepparam         # dev 環境パラメーター
│   ├── main.prod.bicepparam    # prod 環境パラメーター（.gitignore 対象）
│   ├── storage-bootstrap.bicep # ストレージ事前作成用（初回デプロイ前）
│   └── modules/
│       ├── hub-network.bicep
│       ├── spoke-network.bicep
│       ├── firewall.bicep
│       ├── frontend-vmss.bicep
│       ├── backend-vmss.bicep
│       ├── db-vms.bicep
│       ├── keyvault.bicep
│       ├── monitoring.bicep
│       ├── storage.bicep
│       └── storage-roles.bicep
├── frontend/                   # TypeScript / React フロントエンド
│   ├── src/
│   ├── tests/
│   └── package.json
├── backend/                    # Java / Spring Boot バックエンド
│   ├── src/main/java/
│   ├── src/test/java/
│   └── pom.xml
├── db/                         # DB マイグレーション SQL
│   └── migrations/
└── specs/                      # 設計ドキュメント
    └── 001-library-book-search/
```

> **アーキテクチャ決定記録**: 主要な技術的決定の根拠は `docs/adr/ADR.md` を参照すること（ADR-001〜ADR-013）。

---

## 開発の進め方（コンスティテューション準拠）

本プロジェクトはウォーターフォール開発プロセスに従う。

```
[1] 基本設計確認     → plan.md, data-model.md, contracts/api.md を確認
[2] 詳細設計         → tasks.md のタスク内容を元に詳細設計を作成
[3] テスト作成       → 実装前にテストコードを作成（JUnit 5 / Vitest）
[4] テスト実行 → 失敗確認（Red フェーズ）
[5] ソースコード実装 → テストが通るように実装
[6] テスト実行 → 全テスト通過確認（Green フェーズ）
[7] 自主レビュー     → 上流ドキュメントとの整合性確認
[8] 次フェーズへ     → Constitution Check の全項目を確認してから進む
```
