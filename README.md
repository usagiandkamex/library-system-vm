# Library System VM

Azure 仮想マシン（VMSS）上に構築する図書館書籍検索システムのリファレンス実装です。フロントエンド（React + TypeScript）、バックエンド（Spring Boot / Java 21）、PostgreSQL を、Application Gateway・Key Vault・Azure Monitor とともに Bicep で IaC 化しています。AIOps / SRE Agent デモ（予測オートスケール・Chaos Studio・動的アラート）も含みます。

## アーキテクチャ

| レイヤー | 技術 | Azure リソース |
|---|---|---|
| フロントエンド | React 18 + TypeScript（nginx 配信） | VMSS |
| バックエンド | Spring Boot 3.x / Java 21 | VMSS（Internal LB 経由） |
| データベース | PostgreSQL 16（pg_auto_failover） | VM × 2 |
| 公開エンドポイント | TLS 終端・HTTP→HTTPS リダイレクト | Application Gateway v2 |
| ネットワーク | Hub-Spoke VNet / Azure Firewall | VNet Peering |
| 監視 | Azure Monitor / Application Insights | Log Analytics |
| シークレット | Managed Identity で参照 | Key Vault |

## リポジトリ構成

- `backend/` — Spring Boot アプリ（Maven）
- `frontend/` — React + TypeScript（Vite）
- `infra/` — Bicep テンプレートと cloud-init
- `db/migrations/` — Flyway マイグレーション
- `scripts/` — デプロイ・デモ用スクリプト
- `docs/adr/` — アーキテクチャ決定記録（ADR）
- `specs/` — 仕様・計画（Spec Kit）
- `deploy-guide.md` / `aiops-deploy-guide.md` — デプロイ・運用手順書

## ローカル開発

前提: Java 21、Maven 3.9+、Node.js 20+。

```bash
# バックエンド
cd backend
mvn test                 # テスト
mvn package -DskipTests  # ビルド

# フロントエンド
cd frontend
npm ci
npm run test
npm run build
```

## Azure へのデプロイ

Bicep によるインフラ構築とアプリ配置の詳細は [deploy-guide.md](deploy-guide.md) を参照してください。AIOps / SRE Agent デモ環境の構築・運用は [aiops-deploy-guide.md](aiops-deploy-guide.md) を参照してください。

## シークレット管理

- シークレット（DB パスワード、JWT 署名鍵など）はソースに直書きせず、環境変数または Azure Key Vault で管理します。デプロイ時は `JWT_SIGNING_KEY` / `DB_ADMIN_PASSWORD` / `VMSS_ADMIN_PASSWORD` などを環境変数で渡します。
- 本番用パラメーター（`*.prod.bicepparam`）や `.env` は `.gitignore` で除外しています。
- 環境固有の値（Key Vault 名・Storage アカウント名・パブリック IP・サブスクリプション ID など）は手順書内でプレースホルダー化し、`az` CLI で取得する方法を併記しています。

## デモ用アカウント（要変更）

初期データには **デモ用の既知パスワード** が含まれます。検証用途のみを想定しているため、公開環境や実運用では必ず変更してください。

- 一般ユーザー: `user01`〜`user10` / `Password@123`（role=USER）
- 管理者: `admin` / `Password@123`（role=ADMIN）

## ライセンス

[MIT License](LICENSE) の下で公開しています。
