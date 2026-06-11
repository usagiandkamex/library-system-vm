---
description: "タスク一覧: サンプル市図書館書籍検索システム"
---

# Tasks: サンプル市図書館書籍検索システム

**Input**: Design documents from `/specs/001-library-book-search/`

**Prerequisites**: plan.md ✅ / spec.md ✅ / research.md ✅ / data-model.md ✅ / contracts/api.md ✅

**テスト方針**: コンスティテューション原則（原則 IV）および plan.md の指示に従い、テストは実装前に作成・失敗確認（Red）してから実装する（TDD）。

**Organization**: ユーザーストーリー単位でフェーズを構成し、各ストーリーを独立して実装・テスト可能にする。

## Format: `[ID] [P?] [Story?] Description`

- **[P]**: 並列実行可能（異なるファイル、依存関係なし）
- **[Story]**: 対象ユーザーストーリー（US1〜US4）
- ファイルパスを各タスク説明に含める

---

## Phase 1: Setup（プロジェクト初期化）

**目的**: plan.md のプロジェクト構造を作成し、ビルド環境を整備する

- [X] T001 ルートディレクトリ構造を作成する（frontend/, backend/, infra/modules/, db/migrations/）
- [X] T002 [P] フロントエンド npm プロジェクトを初期化する（Vite + React 18 + TypeScript 5.x）in frontend/package.json, frontend/tsconfig.json, frontend/vite.config.ts
- [X] T003 [P] バックエンド Maven プロジェクトを初期化する（Spring Boot 3.x, Java 21, Flyway, Spring Data JPA, Spring Security, JJWT, Testcontainers）in backend/pom.xml
- [X] T004 [P] Bicep インフラのエントリーポイントとパラメーターファイルを作成する in infra/main.bicep, infra/main.bicepparam

**Checkpoint**: `npm install`（frontend）と `mvn validate`（backend）が成功すること

---

## Phase 2: Foundational（ブロッキング前提条件）

**目的**: 全ユーザーストーリーが依存する共通インフラ・データ層・セキュリティ基盤を確立する

**⚠️ CRITICAL**: このフェーズが完了するまで、どのユーザーストーリー実装も開始できない

### DB マイグレーション

- [X] T005 DB テーブル作成マイグレーションを作成する（libraries, books, collections, users の DDL・インデックス・制約）in db/migrations/V001__create_tables.sql
- [X] T006 [P] DB 初期データ投入マイグレーションを作成する（図書館10件・書籍100冊・蔵書データ・利用者10名）in db/migrations/V002__seed_data.sql

### バックエンド共通基盤

- [X] T007 [P] Spring Boot アプリケーション起動クラスと DB 接続設定を作成する in backend/src/main/java/jp/example/library/LibraryApplication.java, backend/src/main/resources/application.yml
- [X] T008 [P] JPA エンティティモデル 4クラスを作成する（Book, Library, Collection, User）in backend/src/main/java/jp/example/library/model/
- [X] T009 [P] JPA Repository インターフェース 4つを作成する（BookRepository, LibraryRepository, CollectionRepository, UserRepository）in backend/src/main/java/jp/example/library/repository/
- [X] T010 [P] DTO クラスを作成する（LoginRequest, LoginResponse, BookSearchResponse, BookDetailResponse）in backend/src/main/java/jp/example/library/dto/
- [X] T011 Spring Security 設定クラスを作成する（JWT フィルター適用、/api/auth/login のみ認証不要）in backend/src/main/java/jp/example/library/config/SecurityConfig.java
- [X] T012 JWT ユーティリティクラスを作成する（トークン生成・検証・有効期限管理、鍵は Key Vault から取得）in backend/src/main/java/jp/example/library/security/JwtUtil.java
- [X] T013 [P] バックエンド共通例外ハンドラーを作成する（GlobalExceptionHandler, 統一エラーレスポンス形式）in backend/src/main/java/jp/example/library/config/GlobalExceptionHandler.java

### フロントエンド共通基盤

- [X] T014 [P] TypeScript 共通型定義を作成する（Book, Library, Collection, User, APIレスポンス型）in frontend/src/types/index.ts
- [X] T015 [P] Axios インスタンスと JWT インターセプター設定を作成する（Authorization ヘッダー自動付与・401時リダイレクト）in frontend/src/lib/apiClient.ts

### Bicep インフラ基盤

- [X] T016 [P] Bicep: Key Vault モジュールを作成する（JWT署名鍵・DBパスワードのシークレット参照）in infra/modules/keyvault.bicep
- [X] T017 [P] Bicep: Log Analytics Workspace + Application Insights モジュールを作成する in infra/modules/monitoring.bicep
- [X] T018 Bicep: ハブ VNet モジュールを作成する（AzureFirewallSubnet /26, AzureFirewallManagementSubnet）in infra/modules/hub-network.bicep
- [X] T019 Bicep: Azure Firewall モジュールを作成する（Standard SKU, HTTPS ポート443 インバウンド許可ポリシー）in infra/modules/firewall.bicep
- [X] T020 Bicep: スポーク VNet モジュールを作成する（frontend/backend/db サブネット・NSG・ハブへの VNet ピアリング・UDR 設定）in infra/modules/spoke-network.bicep

**Checkpoint**: `mvn test -Dtest=LibraryApplicationTests`（DB接続確認）、`az bicep build --file infra/modules/hub-network.bicep` が成功すること

---

## Phase 3: User Story 1 - 書籍検索 (優先度: P1) 🎯 MVP

**ゴール**: 認証済み利用者がキーワードで書籍を検索し、所蔵館・貸出状況を確認できる

**独立テスト**: ログインして `/api/books/search?q=キーワード` でレスポンスが返り、書籍一覧と所蔵館情報が表示されることを確認する

### テスト作成（実装前・US1）

> **⚠️ 実装前にテストを作成し、実行して失敗（Red）することを確認してから実装に進む**

- [X] T021 [P] [US1] BookService の単体テストを作成する（タイトル検索・著者検索・0件検索・書籍詳細取得）in backend/src/test/java/jp/example/library/service/BookServiceTest.java
- [X] T022 [P] [US1] BookController の統合テストを作成する（GET /api/books/search, GET /api/books/{bookId}、認証必須確認・Testcontainers 使用）in backend/src/test/java/jp/example/library/controller/BookControllerTest.java
- [X] T023 [P] [US1] bookService.ts の単体テストを作成する（MSW でAPIモック・検索結果マッピング確認）in frontend/tests/services/bookService.test.ts
- [X] T024 [P] [US1] SearchForm コンポーネントのテストを作成する（キーワード入力・検索ボタン動作）in frontend/tests/components/SearchForm.test.tsx
- [X] T025 [P] [US1] BookList コンポーネントのテストを作成する（書籍一覧表示・0件メッセージ表示）in frontend/tests/components/BookList.test.tsx
- [X] T026 [P] [US1] BookDetail コンポーネントのテストを作成する（書籍詳細・全所蔵館・貸出状況表示）in frontend/tests/components/BookDetail.test.tsx

### バックエンド実装（US1）

- [X] T027 [US1] BookService を実装する（タイトル/著者名キーワード部分一致検索、書籍詳細取得、collections JOIN）in backend/src/main/java/jp/example/library/service/BookService.java
- [X] T028 [US1] BookController を実装する（GET /api/books/search?q=, GET /api/books/{bookId}）in backend/src/main/java/jp/example/library/controller/BookController.java
- [X] T029 [US1] バックエンドテストを実行してすべて通過（Green）することを確認する（`mvn test -Dtest=BookServiceTest,BookControllerTest`）

### フロントエンド実装（US1）

- [X] T030 [P] [US1] bookService.ts を実装する（GET /api/books/search, GET /api/books/{bookId} の呼び出し）in frontend/src/services/bookService.ts
- [X] T031 [P] [US1] SearchForm コンポーネントを実装する（キーワード入力フォーム・検索実行）in frontend/src/components/SearchForm.tsx
- [X] T032 [P] [US1] BookList コンポーネントを実装する（書籍一覧表示・タイトル・著者・所蔵館・貸出状況）in frontend/src/components/BookList.tsx
- [X] T033 [P] [US1] BookDetail コンポーネントを実装する（書籍詳細・全所蔵館一覧・各館の貸出状況）in frontend/src/components/BookDetail.tsx
- [X] T034 [US1] SearchPage を実装する（SearchForm + BookList の統合、書籍選択で BookDetailPage へ遷移）in frontend/src/pages/SearchPage.tsx
- [X] T035 [US1] BookDetailPage を実装する（bookId パラメーター受け取り・BookDetail 表示）in frontend/src/pages/BookDetailPage.tsx
- [X] T036 [US1] フロントエンドテストをすべて実行して通過（Green）することを確認する（`npm test`）

**Checkpoint**: `GET /api/books/search?q=テスト` が認証トークン付きで正しいレスポンスを返し、SearchPage が書籍一覧を表示すること

---

## Phase 4: User Story 2 - ユーザー認証 (優先度: P2)

**ゴール**: 利用者がID/PWでログインしてセッションを取得し、未認証時はログイン画面へリダイレクトされる

**独立テスト**: 正しいID/PWでログインして JWT が返り、誤ったID/PWでログインが拒否され、ログアウトでセッションが破棄されることを確認する

### テスト作成（実装前・US2）

> **⚠️ 実装前にテストを作成し、実行して失敗（Red）することを確認してから実装に進む**

- [X] T037 [P] [US2] AuthService の単体テストを作成する（正常ログイン・誤パスワード・統一エラーメッセージ確認）in backend/src/test/java/jp/example/library/service/AuthServiceTest.java
- [X] T038 [P] [US2] AuthController の統合テストを作成する（POST /api/auth/login 正常・異常系、POST /api/auth/logout、SC-005準拠確認・Testcontainers 使用）in backend/src/test/java/jp/example/library/controller/AuthControllerTest.java
- [X] T039 [P] [US2] authService.ts の単体テストを作成する（MSW でAPIモック・JWT 保存・ログアウト動作）in frontend/tests/services/authService.test.ts
- [X] T040 [P] [US2] LoginForm コンポーネントのテストを作成する（フォーム入力・送信・エラーメッセージ表示）in frontend/tests/components/LoginForm.test.tsx

### バックエンド実装（US2）

- [X] T041 [US2] AuthService を実装する（bcrypt パスワード検証・JWT 発行・last_login_at 更新・統一エラーメッセージ）in backend/src/main/java/jp/example/library/service/AuthService.java
- [X] T042 [US2] AuthController を実装する（POST /api/auth/login, POST /api/auth/logout）in backend/src/main/java/jp/example/library/controller/AuthController.java
- [X] T043 [US2] バックエンドテストをすべて実行して通過（Green）することを確認する（`mvn test -Dtest=AuthServiceTest,AuthControllerTest`）

### フロントエンド実装（US2）

- [X] T044 [P] [US2] authService.ts を実装する（POST /api/auth/login・logout、JWT を localStorage に保存）in frontend/src/services/authService.ts
- [X] T045 [P] [US2] LoginForm コンポーネントを実装する（ID/PW 入力フォーム・エラーメッセージ表示・HTTPS 強制確認）in frontend/src/components/LoginForm.tsx
- [X] T046 [US2] LoginPage を実装する（LoginForm の配置、ログイン成功後 SearchPage へ遷移）in frontend/src/pages/LoginPage.tsx
- [X] T047 [US2] App.tsx にルーティングと認証ガードを実装する（未認証時 LoginPage へリダイレクト）in frontend/src/App.tsx
- [X] T048 [US2] フロントエンドテストをすべて実行して通過（Green）することを確認する（`npm test`）

**Checkpoint**: ブラウザで LoginPage が表示され、正しいID/PWでログインして SearchPage に遷移し、未認証での直接アクセスが LoginPage にリダイレクトされること

---

## Phase 5: User Story 3 - システム可用性（冗長稼働）(優先度: P3)

**ゴール**: 各層（フロントエンド VMSS・バックエンド VMSS・DB primary/replica）で1台 VM が停止してもサービスが継続する

**独立テスト**: `az deployment group what-if` でデプロイ計画を検証し、各 VMSS の minimum capacity が 2 台であることを確認する

### Bicep 実装（US3）

- [X] T049 [P] [US3] Bicep: フロントエンド VMSS + Application Gateway モジュールを実装する（Ubuntu 22.04 + nginx、最小2台・自動スケール・HTTP→HTTPS リダイレクト・Key Vault TLS 証明書参照・UserAssigned Managed Identity・FR-010準拠）in infra/modules/frontend-vmss.bicep
- [X] T050 [P] [US3] Bicep: バックエンド VMSS + Internal Load Balancer モジュールを実装する（Ubuntu 22.04 + JRE 21、最小2台・自動スケール）in infra/modules/backend-vmss.bicep
- [X] T051 [P] [US3] Bicep: DB primary/replica VM モジュールを実装する（Ubuntu 22.04 + PostgreSQL 16 + pg_auto_failover、2台固定）in infra/modules/db-vms.bicep
- [X] T052 [US3] Bicep: main.bicep に全モジュールを組み込み完成させる（hub-network, firewall, spoke-network, frontend-vmss, backend-vmss, db-vms, keyvault, keyvault-roles, monitoring）in infra/main.bicep
- [X] T053 [US3] `az bicep build` で全モジュールのコンパイル検証を実行する（エラーゼロを確認）
- [X] T054 [US3] `az deployment group what-if` でデプロイ事前検証を実行する in infra/main.bicepparam

**Checkpoint**: `what-if` の結果で VMSS minimum capacity が各 2 台・pg_auto_failover 設定の 2VM が確認できること

---

## Phase 6: User Story 4 - 監視によるサービス状態確認 (優先度: P4)

**ゴール**: Azure Monitor が各 VM の OSプロセス以上のレイヤーを監視し、異常検知時にアラートを通知する

**独立テスト**: デプロイ後に Log Analytics で VM プロセスのメトリクスが収集され、テストアラートが Action Group のメール通知に届くことを確認する

### Bicep 実装（US4）

- [X] T055 [P] [US4] Bicep: monitoring.bicep を完成させる（Log Analytics Workspace、Application Insights、VM プロセス監視アラートルール、Action Group メール通知）in infra/modules/monitoring.bicep
- [X] T056 [US4] バックエンド pom.xml に Application Insights SDK を追加し、application.yml で接続文字列を設定する in backend/pom.xml, backend/src/main/resources/application.yml
- [X] T057 [US4] main.bicep の monitoring モジュール参照を確認し、VM への Azure Monitor Agent 拡張インストール設定を各 VMモジュールに追加する in infra/modules/frontend-vmss.bicep, infra/modules/backend-vmss.bicep, infra/modules/db-vms.bicep

**Checkpoint**: デプロイ後に Azure Portal の Log Analytics で VM ハートビートが確認でき、アラートルールが有効であること

---

## Phase 7: Polish & Cross-Cutting Concerns

**目的**: 全ストーリーにまたがる仕上げとセキュリティ・品質確認

- [X] T058 [P] VMSS 向け Cloud-init スクリプトを作成する（フロントエンド: nginx + React ビルド成果物配置、バックエンド: JRE 21 + Spring Boot JAR 起動）in infra/scripts/frontend-cloud-init.yml, infra/scripts/backend-cloud-init.yml
- [X] T059 [P] Application Gateway の HTTP→HTTPS 強制リダイレクトルールが frontend-vmss.bicep に含まれていることを確認する（FR-010 最終検証）in infra/modules/frontend-vmss.bicep
- [X] T060 [P] 全バックエンドテストを実行してすべて通過することを確認する（`mvn verify` でカバレッジレポート生成）
- [X] T061 [P] 全フロントエンドテストを実行してすべて通過することを確認する（`npm run test:coverage` でカバレッジレポート生成）
- [X] T062 quickstart.md を最終確認・更新する（Bicep デプロイ手順・VMSS Cloud-init 設定・Azure Monitor Agent 確認手順）in specs/001-library-book-search/quickstart.md

---

## Dependencies & Execution Order

### フェーズ依存関係

- **Setup (Phase 1)**: 依存なし・即開始可能
- **Foundational (Phase 2)**: Phase 1 完了後・**全ユーザーストーリーをブロック**
- **US1 書籍検索 (Phase 3)**: Phase 2 完了後 → **MVP の最小検証可能単位**
- **US2 認証 (Phase 4)**: Phase 2 完了後（Phase 3 と並行可能）
- **US3 可用性 (Phase 5)**: Phase 2 完了後（Phase 3/4 と並行可能）
- **US4 監視 (Phase 6)**: Phase 5 完了後（monitoring.bicep は Phase 2 で作成済みのため実体は Phase 5 後）
- **Polish (Phase 7)**: 全ユーザーストーリーフェーズ完了後

### ユーザーストーリー依存関係

```
Setup (1) ──► Foundational (2) ──► US1 書籍検索 (3)  ──► Polish (7)
                                 ├──► US2 認証   (4)  ──►
                                 ├──► US3 可用性 (5)  ──►
                                 └──► US4 監視   (6)  ──►
                                       ↑
                              (US5 depends on US3 for VMSS)
```

### ユーザーストーリー内の依存関係

- テスト作成 → テスト実行（失敗確認） → 実装 → テスト実行（通過確認）の順を厳守する
- モデル/Repository → Service → Controller → DTO の順で実装する
- コンポーネント → ページ → ルーティングの順で実装する

### 並列実行の機会

- Phase 2 で [P] マーク付きの T007〜T015 は同時進行可能
- Phase 2 で Bicep モジュール T016〜T017 は T018（ハブ VNet）と並行可能
- Phase 3 でテスト T021〜T026 はすべて並列作成可能
- Phase 3 でコンポーネント T031〜T033 は並列実装可能
- Phase 5 で T049〜T051（各 VMSS モジュール）は並列実装可能

---

## Parallel Example: User Story 1（US1 書籍検索）

```bash
# テスト作成フェーズ（並列）
Task T021: BookServiceTest.java を作成する
Task T022: BookControllerTest.java を作成する
Task T023: bookService.test.ts を作成する
Task T024: SearchForm.test.tsx を作成する

# ↓ テスト実行して全テスト失敗を確認（Red）↓

# バックエンド実装（順次）
Task T027: BookService.java を実装する
Task T028: BookController.java を実装する（T027 完了後）
Task T029: バックエンドテスト実行・通過確認（T028 完了後）

# フロントエンド実装（コンポーネントは並列、ページは順次）
Task T030: bookService.ts を実装する
Task T031: SearchForm.tsx を実装する     ─┐ 並列
Task T032: BookList.tsx を実装する       ─┤ 並列
Task T033: BookDetail.tsx を実装する     ─┘ 並列
Task T034: SearchPage.tsx を実装する（T031-T033 完了後）
Task T036: フロントエンドテスト実行・通過確認
```

---

## Implementation Strategy

### MVP First（US1 書籍検索のみ）

1. Phase 1: Setup 完了
2. Phase 2: Foundational 完了（全ストーリーのブロッカー解除）
3. Phase 3: US1 書籍検索 完了
4. **STOP & VALIDATE**: `POST /api/auth/login` + `GET /api/books/search` でエンドツーエンド動作確認
5. MVP としてデプロイ・デモ可能

### Incremental Delivery

1. Phase 1 + 2: セットアップ・基盤完了
2. Phase 3: US1 書籍検索 → 独立テスト確認 → デモ（MVP！）
3. Phase 4: US2 認証フロー → 独立テスト確認 → デモ
4. Phase 5: US3 可用性（VMSS冗長化）→ `what-if` 検証 → デプロイ
5. Phase 6: US4 監視 → アラート動作確認
6. Phase 7: 仕上げ

### 並列チーム戦略

複数開発者がいる場合：
1. 全員で Phase 1 + 2 を完成させる
2. Foundational 完了後:
   - 開発者 A: US1 書籍検索（バックエンド）
   - 開発者 B: US1 書籍検索（フロントエンド）
   - 開発者 C: US3 可用性（Bicep VMSS モジュール）

---

## Phase 8: Deployment Fixes（初回デプロイで判明した修正）

**目的**: `az deployment sub create` 実行時に発生したエラーを修正し、デプロイ成功状態にする

> このフェーズのタスクはフィーチャー実装完了後（Phase 7 完了後）に実施された。  
> 各決定の根拠は `docs/adr/ADR.md` を参照すること。

- [X] T063 VMSS VM サイズを `Standard_B2s` → `Standard_D2s_v3` に変更する  
  （SkuNotAvailable in japaneast）  
  in infra/modules/frontend-vmss.bicep, infra/modules/backend-vmss.bicep  
  → **ADR-010**

- [X] T064 VMSS 認証方式を SSH キーなし → ID/PW 認証に変更し `vmssAdminPassword` パラメーターを追加する  
  （InvalidParameter: SSH または ID/PW のいずれかを必須）  
  in infra/modules/frontend-vmss.bicep, infra/modules/backend-vmss.bicep, infra/main.bicep, infra/main.bicepparam  
  → **ADR-011**

- [X] T065 Key Vault 名パターンを `kv-${env}-${take(uniqueString(...), 8)}` に変更し 24 文字制限に準拠させる  
  （旧パターンが 29 文字超）  
  in infra/modules/keyvault.bicep  
  → **ADR-012**

- [X] T066 VMSS upgradePolicy を `Rolling` → `Manual` に変更する  
  （Rolling にはヘルスプローブまたはヘルス拡張機能が必須）  
  in infra/modules/frontend-vmss.bicep, infra/modules/backend-vmss.bicep

- [X] T067 必要リソースプロバイダー（7件）を deploy-guide.md セクション 4.1.1 に記載し `Microsoft.OperationalInsights` 追加・`Microsoft.DBforMySQL` 削除する  
  in deploy-guide.md  
  → **ADR-013**

- [X] T068 docs/adr/ADR.md を作成し 13 件のアーキテクチャ決定記録を記述する  
  in docs/adr/ADR.md

- [X] T069 `.specify/memory/constitution.md` に原則 VI（ADR 義務化）を追記する  
  in .specify/memory/constitution.md

- [X] T070 NSG を AGW サブネット用（`nsg-appgateway-${env}`）とフロントエンドサブネット用（`nsg-frontend-${env}`）に分離する  
  （AGW 専用: HTTP/HTTPS/管理ポート 65200-65535 許可、フロントエンド専用: AGW サブネットからの port 80 のみ許可）  
  in infra/modules/spoke-network.bicep  
  → **ADR-014**

- [X] T071 cloud-init から Azure CLI を削除し、IMDS エンドポイント直接 curl によるマネージド ID トークン取得に変更する  
  （`packages:` ブロックでの nginx インストール失敗 + `az login --identity` の RBAC 伝播前タイムアウトを解消）  
  in infra/scripts/frontend-cloud-init.yml  
  → **ADR-015**

**Checkpoint**: `az bicep build --file main.bicep` がエラー 0 件であること

---

## Notes

- `[P]` タスク = 異なるファイル・依存関係なしで並列実行可能
- `[Story]` ラベルは各タスクをユーザーストーリーにトレーサブルにする
- 各テストは実装前に作成し、失敗（Red）確認後に実装（Green）へ進む
- 上流ドキュメント（spec.md, plan.md, data-model.md, contracts/api.md）との整合性を各フェーズ完了時に確認する（コンスティテューション原則 IV）
- フェーズ品質ゲートを通過してから次フェーズへ進む（コンスティテューション原則 V）
- アーキテクチャに関わる技術的決定は必ず ADR を作成する（コンスティテューション原則 VI、`docs/adr/ADR.md` 参照）

---

## Feedback（実装・デプロイ検証で判明した仕様上の問題）

> 2026-06-05 初回デプロイ検証（Spring Boot 起動 〜 ログイン動作確認）で以下の問題が判明した。  
> 次回スプリント or 仕様改訂時に対応すること。

### FB-001: `pom.xml` に `spring-boot-starter-actuator` 未定義

- **影響**: LBヘルスプローブ（`GET /actuator/health`）が 404 → 401 となりプローブ失敗。インスタンスが unhealthy 扱いになりフロントエンドから 504 が返る。
- **原因**: plan.md / spec.md に「LBヘルスプローブは `/actuator/health`」と記載があるが、`pom.xml` への actuator 依存追加が漏れていた。
- **修正内容**: `pom.xml` に `spring-boot-starter-actuator` を追加（2026-06-05 適用済み）。
- **仕様改訂案**: plan.md の依存関係一覧に `spring-boot-starter-actuator` を明記する。

### FB-002: Spring Security の `/error` パス許可漏れ

- **影響**: Actuator エンドポイントが存在しない状態では Spring が `/error` にフォワードし、そのパスが認証要求されて 401 になる（`FB-001` と複合）。また将来的に他の未設定パスでも同様の問題が発生しうる。
- **修正内容**: `SecurityConfig.java` の `permitAll` に `new AntPathRequestMatcher("/error")` を追加（2026-06-05 適用済み）。
- **仕様改訂案**: spec.md のセキュリティ要件に「`/error` エンドポイントは認証不要」を明記する。

### FB-003: V002 シードデータのパスワードハッシュが不正

- **影響**: `user01`〜`user10` で `Password@123` によるログインが常に失敗する。
- **原因**: `V002__seed_data.sql` に記載の `$2a$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewYpfQN2YHMle2Oa` は `Password@123` の BCrypt ハッシュではない（一致しないことを Node.js bcryptjs で確認）。
- **修正内容**: 正しいハッシュ `$2b$12$sdhbU1Ka5ux99/33PWpBluga.ESPcybDudqWFz35Q7L5b3wn6M8.K` に差し替え、DB データも直接 UPDATE（2026-06-05 適用済み）。
- **仕様改訂案**: シードデータ生成は `BCryptPasswordEncoder.encode()` を用いた検証済みハッシュを使用すること。コメントに「生成コマンド・検証済み日付」を明記する運用ルールを設ける。

### FB-004: AGW TLS 実装に必要な UserAssigned Managed Identity が仕様に未記載

- **影響**: Application Gateway が Key Vault から TLS 証明書を取得するには UserAssigned Managed Identity が必須だが、Bicep 設計に指定がなく実装時に判明した。
- **原因**: AGW の `keyVaultSecretId` 参照は SystemAssigned MI では不可能。spec.md / plan.md の AGW 記述が HTTP→HTTPS リダイレクトのエントリポイント層のみであり、TLS 証明書管理の MI 要件が記載されていなかった。
- **修正内容**:
  1. `frontend-vmss.bicep` に `id-agw-${env}` UserAssigned MI リソースを追加し AGW の `identity` ブロックに結紐け（2026-06-05 適用済み）
  2. `keyvault-roles.bicep` を新規作成（AGW MI + バックエンド VMSS → `Key Vault Secrets User`）し `main.bicep` に `kvRoles` モジュールとして追加（2026-06-05 適用済み）
  3. `main.bicep` の `frontendVmss` モジュール呼び出しに `tlsCertSecretId` パラメーターを追加（2026-06-05 適用済み）
- **仕様改訂案**: plan.md の AGW 記述に「UserAssigned Managed Identity が必須」であること、および `keyvault-roles.bicep` の必要性を明記する。
