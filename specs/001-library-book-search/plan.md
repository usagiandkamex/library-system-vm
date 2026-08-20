# Implementation Plan: サンプル市図書館書籍検索システム

**Branch**: `main` | **Date**: 2026-05-29 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/001-library-book-search/spec.md`

## Summary

サンプル市内10図書館の蔵書100冊を、ID/PW認証後にキーワード検索できるWebシステム。
フロントエンド（TypeScript/React）・バックエンド（Java/Spring Boot）・DB（PostgreSQL）の
3層構成を Azure VMSS 上に構築し、各層で1台のVMが停止してもサービスを継続できる冗長性を確保する。
インフラは Azure Bicep により IaC 化する。

## Technical Context

**Language/Version**: TypeScript 5.x（フロントエンド）、Java 21 LTS（バックエンド）

**Primary Dependencies**:
- フロントエンド: React 18、Vite、React Router、Axios、Vitest、React Testing Library、MSW
- バックエンド: Spring Boot 3.x、Spring Security、Spring Data JPA、JJWT、JUnit 5、Testcontainers
- インフラ: Azure Bicep、Azure Firewall、Azure VMSS、Azure Application Gateway、Azure Internal Load Balancer、Azure Key Vault、Log Analytics Workspace、Application Insights

**Storage**: PostgreSQL 16（primary + replica の 2VM 構成、pg_auto_failover によるフェイルオーバー）

**Testing**:
- フロントエンド: Vitest + React Testing Library + MSW
- バックエンド: JUnit 5 + Spring Boot Test + Testcontainers（PostgreSQL コンテナ）
- インフラ: `az bicep build` + `az deployment sub what-if`

**Target Platform**: Azure Japan East リージョン、Ubuntu 22.04 LTS on VMSS/VM

**Project Type**: Web application（SPA フロントエンド + REST API バックエンド）

**Performance Goals**: 書籍検索レスポンス 5 秒以内（10 同時ユーザー想定、厳格な SLA なし）

**Constraints**: 最大 10 名の同時利用、書籍 100 冊・図書館 10 館の固定データ、単一リージョン（Japan East）、拡張性考慮なし、Azure サブスクリプション Owner ロール付与済みをスタートポイントとする

**Scale/Scope**: 10 ユーザー、100 書籍、10 図書館

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

Library System VM コンスティテューション準拠確認（`.specify/memory/constitution.md` 参照）：

- [x] **原則 I（仕様駆動開発）**: spec.md が存在し、計画フェーズ開始前に内容を確認済み
- [x] **原則 II（ウォーターフォール）**: 仕様（spec.md）が確定後に計画フェーズへ移行している
- [x] **原則 III（ドキュメント整合性）**: plan.md の内容は spec.md の要件・前提条件と整合している
- [x] **原則 IV（自主レビュー）**: 設計フェーズ完了後に spec.md との整合性を再確認済み（下記参照）
- [x] **原則 V（品質ゲート）**: 必須成果物（research.md, data-model.md, contracts/, quickstart.md）が揃ってから次フェーズへ進む

### 自主レビュー記録（設計後）

| 確認項目 | 結果 |
|---------|------|
| FR-001〜FR-009 すべてに対応する設計要素が存在するか | ✅ |
| 「各層で1台停止してもサービス継続」(FR-007) を設計に反映しているか | ✅ VMSS (frontend/backend) + pg_auto_failover (DB) |
| 「OSプロセス以上の監視」(FR-008) を設計に反映しているか | ✅ Azure Monitor Agent + Application Insights |
| 「インターネットインバウンドをFW経由」(FR-009) を設計に反映しているか | ✅ Azure Firewall（ハブ VNet）→ Application Gateway（スポーク VNet） |
| 認証失敗メッセージがID存在を漏らさない設計か (SC-005) | ✅ JWT + 統一エラーメッセージ |
| DB 層に VMSS を使わない理由がドキュメント化されているか | ✅ research.md に記載 |
| 「データセンター単一・国内」前提条件に対応しているか | ✅ Japan East 単一リージョン |
| ハブスポーク構成の採用根拠がドキュメント化されているか | ✅ research.md セクション9 に記載 |

### 自主レビュー記録（初回デプロイ後・2026-05-29）

実際の `az deployment sub create` 実行時に判明した問題と対応を記録する。

| 判明した問題 | 原因 | 対応 | 関連 ADR |
|------------|------|------|----------|
| `SkuNotAvailable` — `Standard_B2s` が Japan East で利用不可 | サブスクリプション制限 | VMSS VM サイズを `Standard_D2s_v3` に変更 | ADR-010 |
| `InvalidParameter: Authentication using either SSH or by user name and password must be enabled` | `publicKeys: []`（空）+ `disablePasswordAuthentication: true` で認証手段がゼロ | ID/PW 認証に変更、`vmssAdminPassword` パラメーター追加 | ADR-011 |
| Key Vault 名が 24 文字制限を超過（29 文字） | `kv-library-${env}-${uniqueString(...)}` パターン | `kv-${env}-${take(uniqueString(...), 8)}` に変更（最大 16 文字） | ADR-012 |
| `Microsoft.AlertsManagement` プロバイダー未登録でデプロイ失敗 | サブスクリプションへの未登録 | 7 プロバイダーの登録手順を deploy-guide.md に追加 | ADR-013 |
| `Rolling` アップグレードモードでヘルスプローブ未設定エラー | Rolling モードはヘルスプローブまたはヘルス拡張機能が必須 | `Manual` に変更（cloud-init による初回セットアップ用途のため適切） | — |
| AGW サブネットと VMSS サブネットが同一 NSG を共有（AGW 管理ポート 65200-65535 がフロントエンド VMSS に不要に開放） | `nsg-frontend-${env}` を AGW・フロントエンド両サブネットに適用していた | `nsg-appgateway-${env}`（AGW 専用: HTTP/HTTPS/管理ポート）と `nsg-frontend-${env}`（フロント専用: AGW サブネットからの port 80 のみ）に分離 | ADR-014 |
| cloud-init の `packages:` ブロックでの nginx インストール失敗 + `az login --identity` が RBAC 伝播前に全 30 回タイムアウト | apt ロック競合（unattended-upgrades）と RBAC 伝播待ち（最大 15 分）が cloud-init の早期実行と衝突 | Azure CLI を削除し IMDS エンドポイント直接 curl でトークン取得に変更。nginx インストールを `runcmd:` に移動し apt ロック待ちリトライを追加 | ADR-015 |

### 自主レビュー記録（HTTPS 実装・2026-06-05）

| 判明した問題・対応事項 | 原因 | 対応 | 関連 ADR |
|------------|------|------|----------|
| AGW が TLS 証明書を参照するには UserAssigned Managed Identity が必要 | AGW の KeyVault 証明書参照は SystemAssigned MI では不可（UserAssigned MI のみ） | `id-agw-${env}` UserAssigned MI を `frontend-vmss.bicep` 内に定義し、`identity` ブロックで AGW に付与 | — |
| AGW UserAssigned MI への Key Vault Secrets User ロールが既存モジュールに存在しなかった | `storage-roles.bicep` はストレージ専用であり Key Vault のロール管理が不足 | `keyvault-roles.bicep` を新規作成（AGW MI + バックエンド VMSS → Key Vault Secrets User）し `main.bicep` に組み込み | — |
| TLS 証明書の管理方法 | 本番では ACM/DigiCert 等の正式証明書が理想だが、MVP では自己署名証明書で実装を検証 | `New-SelfSignedCertificate`（SAN: `library.example.jp`, `<agw-public-ip>`）で PFX 生成し Key Vault の `agw-tls-cert` としてインポート。証明書 URI は `https://<kv-name>.vault.azure.net/secrets/agw-tls-cert`。IP は `az network public-ip show -g rg-library-vmss-prod -n pip-agw-prod --query ipAddress -o tsv`、KV 名は `az keyvault list -g rg-library-vmss-prod --query "[0].name" -o tsv` で取得 | — |

### 自主レビュー記録（フルスクラッチ再デプロイ・2026-06-11）

| 判明した問題・対応事項 | 原因 | 対応 | 関連 ADR |
|------------|------|------|----------|
| `az group delete` が `ResourceGroupDeletionBlocked` で失敗 | フロントエンド VMSS と AGW の循環依存が残ったまま RG 削除すると ARM がブロックする | AGW 本体を先に `az network application-gateway delete` で削除してから `az group delete` を実行。deploy-guide.md §13.2 に手順を追加 | — |
| Key Vault 証明書インポートが `ForbiddenByConnection` で失敗 | §6.3 手順①（一時パブリックアクセス開放）をスキップ、または開放直後（伝播待ち不足）に手順②を実行した | deploy-guide.md §6.3 に「①実行後 60 秒待機しないと②が失敗」の警告を追記。待機時間を 30 秒 → 60 秒に修正 | — |
| PostgreSQL が `listen_addresses='localhost'` のためバックエンドから `Connection refused`（フルスクラッチ後も再発） | DB VM の cloud-init に `listen_addresses` 変更と `pg_hba.conf` のバックエンドサブネット許可が含まれていなかった | `infra/modules/db-vms.bicep` の cloud-init `runcmd` に `sed` + `pg_hba.conf` 追加 + `systemctl restart postgresql@16-main` を追加（プライマリ・レプリカ両 VM）。deploy-guide.md §14 にトラブルシューティング項目を追加 | — |
| `az vm run-command invoke --scripts @"..."@` でシェルスクリプトの引用符が破損 | Azure CLI の JSON エンコード時に `@"..."@` 内の二重引用符がネストして `sed` 等のコマンドが壊れる | Base64 エンコード方式（`$b64 = [Convert]::ToBase64String(...); --scripts "echo $b64 | base64 -d | bash"`）に変更。deploy-guide.md §4.7 手動リカバリを同方式に修正 | — |

## Project Structure

### Documentation (this feature)

```text
specs/001-library-book-search/
├── plan.md              # 本ファイル（基本設計）
├── research.md          # 技術調査・意思決定記録
├── data-model.md        # データモデル設計
├── quickstart.md        # 開発環境構築手順
├── contracts/
│   └── api.md           # REST API コントラクト定義
└── tasks.md             # タスク一覧（/speckit.tasks で生成）
```

### Source Code (repository root)

```text
infra/
├── main.bicep                      # Bicep エントリーポイント（targetScope = 'subscription'）
├── main.bicepparam                 # デプロイパラメーター（dev 環境、Git 管理対象）
├── main.prod.bicepparam            # デプロイパラメーター（prod 環境、.gitignore 対象）
├── storage-bootstrap.bicep        # ストレージ事前作成用（アーティファクトアップロード前に実行）
└── modules/
    ├── hub-network.bicep           # ハブ VNet・サブネット（AzureFirewallSubnet 等）
    ├── firewall.bicep              # Azure Firewall + ポリシー（HTTPS インバウンド許可）
    ├── spoke-network.bicep         # スポーク VNet・サブネット・NSG（AGW/フロントエンド/バックエンド/DB 別）・UDR・ハブへのピアリング
    ├── frontend-vmss.bicep         # フロントエンド VMSS + Application Gateway（UserAssigned MI・Key Vault TLS 証明書参照・HTTP→HTTPS リダイレクト）
    ├── backend-vmss.bicep          # バックエンド VMSS + Internal Load Balancer
    ├── db-vms.bicep                # DB primary/replica VM + pg_auto_failover
    ├── keyvault.bicep              # Key Vault（JWT 鍵・DB パスワード・VMSS 管理パスワード）
    ├── keyvault-roles.bicep        # Key Vault RBAC ロール割り当て（AGW UserAssigned MI + バックエンド VMSS → Key Vault Secrets User）
    ├── monitoring.bicep            # Log Analytics + App Insights + アラート
    ├── storage.bicep               # アーティファクト配布用ストレージアカウント
    └── storage-roles.bicep         # VMSS マネージド ID → ストレージ Blob Data Reader RBAC

frontend/
├── src/
│   ├── components/
│   │   ├── LoginForm.tsx
│   │   ├── SearchForm.tsx
│   │   ├── BookList.tsx
│   │   └── BookDetail.tsx
│   ├── pages/
│   │   ├── LoginPage.tsx
│   │   ├── SearchPage.tsx
│   │   └── BookDetailPage.tsx
│   ├── services/
│   │   ├── authService.ts
│   │   └── bookService.ts
│   ├── types/
│   │   └── index.ts
│   └── App.tsx
├── tests/
│   ├── components/
│   └── services/
├── package.json
└── tsconfig.json

backend/
├── src/
│   ├── main/java/jp/example/library/
│   │   ├── LibraryApplication.java
│   │   ├── controller/
│   │   │   ├── AuthController.java
│   │   │   └── BookController.java
│   │   ├── service/
│   │   │   ├── AuthService.java
│   │   │   └── BookService.java
│   │   ├── repository/
│   │   │   ├── BookRepository.java
│   │   │   ├── LibraryRepository.java
│   │   │   └── UserRepository.java
│   │   ├── model/
│   │   │   ├── Book.java
│   │   │   ├── Library.java
│   │   │   ├── Collection.java
│   │   │   └── User.java
│   │   └── dto/
│   │       ├── LoginRequest.java
│   │       ├── LoginResponse.java
│   │       ├── BookSearchResponse.java
│   │       └── BookDetailResponse.java
│   └── test/java/jp/example/library/
│       ├── controller/
│       │   ├── AuthControllerTest.java
│       │   └── BookControllerTest.java
│       └── service/
│           ├── AuthServiceTest.java
│           └── BookServiceTest.java
└── pom.xml

db/
└── migrations/
    ├── V001__create_tables.sql
    └── V002__seed_data.sql
```

**Structure Decision**: フロントエンド・バックエンド・インフラ・DBマイグレーションを独立ディレクトリに分離。
各層は独立してビルド・テスト可能な構成。インフラは `infra/` に集約し Bicep モジュール化。

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

本フィーチャーでは Constitution Check の違反なし。
