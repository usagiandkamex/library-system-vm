---
description: "タスク一覧: ユーザーロールと貸出履歴管理"
---

# Tasks: ユーザーロールと貸出履歴管理

**Input**: Design documents from `/specs/003-user-roles-loan-management/`

**Prerequisites**: plan.md ✅ / spec.md ✅ / research.md ✅ / data-model.md ✅ / contracts/api.md ✅

**テスト方針**: 001 の方針を踏襲し、テストを先行作成・失敗確認（Red）してから実装する（TDD）。

**Organization**: ユーザーストーリー単位でフェーズを構成する（US1〜US4）。
**ステータス**: 全タスク実装完了（2026-08-17）。backend 34 テスト / frontend 42 テストパス、ビルド成功。
## Format: `[ID] [P?] [Story?] Description`

- **[P]**: 並列実行可能（異なるファイル、依存関係なし）
- **[Story]**: 対象ユーザーストーリー（US1〜US4）
- ファイルパスを各タスク説明に含める

---

## Phase 1: DB スキーマ（全ストーリーの前提）

- [x] T001 `users.role` 列追加と `loans` テーブルを作成する in db/migrations/V003__add_role_and_loans.sql
- [x] T002 管理者ユーザー `admin` と貸出履歴シードを投入する in db/migrations/V004__seed_loans_and_admin.sql
- [x] T003 [P] V003/V004 を backend/src/main/resources/db/migration/ にも同一内容で配置する

**Checkpoint**: Flyway 適用でマイグレーションが成功すること

---

## Phase 2: バックエンド認可基盤（US4 の前提、全ストーリーに影響）

- [x] T004 [US4] `User` に `role` フィールドを追加する in backend/src/main/java/jp/example/library/model/User.java
- [x] T005 [US1][US3] `Loan` エンティティを作成する in backend/src/main/java/jp/example/library/model/Loan.java
- [x] T006 [US1][US3] `LoanRepository`（findByUserId, findByUserUsername）を作成する in backend/src/main/java/jp/example/library/repository/LoanRepository.java
- [x] T007 [US4] `JwtUtil` に role クレームの付与・抽出を追加する in backend/src/main/java/jp/example/library/security/JwtUtil.java
- [x] T008 [US4] `JwtAuthFilter` で role から `ROLE_*` 権限を設定する in backend/src/main/java/jp/example/library/security/JwtAuthFilter.java
- [x] T009 [US4] `AuthService.login` で role を含めてトークン発行し、`LoginResponse` に role を追加する in backend/src/main/java/jp/example/library/service/AuthService.java, dto/LoginResponse.java
- [x] T010 [US2][US3] `SecurityConfig` にパスベース認可（POST /api/books と /api/loans/users/** を hasRole('ADMIN')）を追加する in backend/src/main/java/jp/example/library/config/SecurityConfig.java

**Checkpoint**: ログインで role 付き JWT が発行され、認可ルールが適用されること

---

## Phase 3: バックエンド API

- [x] T011 [P][US1] 自身の貸出履歴取得のテストを作成する（Red）in backend/src/test/java/.../LoanControllerTest.java
- [x] T012 [P][US3] 他ユーザー履歴取得・ユーザー一覧取得のテスト（ADMIN 200 / USER 403）を作成する（Red）in backend/src/test/java/.../LoanControllerTest.java
- [x] T013 [P][US2] 蔵書追加のテスト（ADMIN 201 / USER 403 / 重複 409）を作成する（Red）in backend/src/test/java/.../BookControllerTest.java
- [x] T014 [US1][US3] `LoanListResponse` / `UserListResponse` DTO を作成する in backend/src/main/java/jp/example/library/dto/
- [x] T015 [US1][US3] `LoanService`（自身・指定ユーザーの履歴、ユーザー一覧）を作成する in backend/src/main/java/jp/example/library/service/LoanService.java
- [x] T016 [US1][US3] `LoanController`（GET /api/loans/me, /api/loans/users, /api/loans/users/{userId}）を作成する in backend/src/main/java/jp/example/library/controller/LoanController.java
- [x] T017 [US2] `CreateBookRequest` DTO と `BookService.addBook`（ISBN 重複検証）を追加する in backend/src/main/java/jp/example/library/dto/CreateBookRequest.java, service/BookService.java
- [x] T018 [US2] `BookController` に POST /api/books を追加する in backend/src/main/java/jp/example/library/controller/BookController.java
- [x] T019 [US2] `GlobalExceptionHandler` に 403/409（DUPLICATE_ISBN）ハンドリングを追加する in backend/src/main/java/jp/example/library/config/GlobalExceptionHandler.java

**Checkpoint**: Phase 3 のテストがすべてグリーンになること

---

## Phase 4: フロントエンド（MUI・全ページ）

- [x] T020 MUI を導入し ThemeProvider + CssBaseline を設定する in frontend/package.json, frontend/src/main.tsx
- [x] T021 型定義を追加する（Role, LoanResponse, UserSummary, CreateBookRequest, LoginResponse.role）in frontend/src/types/index.ts
- [x] T022 [US4] `authService` に role 保存・getRole・isAdmin を追加する in frontend/src/services/authService.ts
- [x] T023 [P][US1][US3] `loanService`（getMyLoans, getUserLoans, getUsers）を作成する in frontend/src/services/loanService.ts
- [x] T024 [P][US2] `bookService` に createBook を追加する in frontend/src/services/bookService.ts
- [x] T025 [US4] 共通 `Layout`（MUI AppBar、ロール別ナビ）を作成する in frontend/src/components/Layout.tsx
- [x] T026 [US4] `App.tsx` を刷新する（/home 起点、RequireAuth/RequireAdmin、各ルート）in frontend/src/App.tsx
- [x] T027 [US4] `HomePage`（機能カード）を作成する in frontend/src/pages/HomePage.tsx
- [x] T028 [US1] `MyLoansPage`（自身の履歴テーブル）を作成する in frontend/src/pages/MyLoansPage.tsx
- [x] T029 [US3] `UserLoansPage`（ユーザー選択 + 履歴テーブル）を作成する in frontend/src/pages/UserLoansPage.tsx
- [x] T030 [US2] `AddBookPage`（蔵書追加フォーム）を作成する in frontend/src/pages/AddBookPage.tsx
- [x] T031 [US4] `LogoutPage`（トークン破棄 → ログイン）を作成する in frontend/src/pages/LogoutPage.tsx
- [x] T032 既存 LoginPage / SearchPage / BookDetailPage と各コンポーネントを MUI 化する in frontend/src/pages/, frontend/src/components/

**Checkpoint**: 全ページがマテリアルデザインで表示され、ロール別ナビが機能すること

---

## Phase 5: フロントエンドテスト

- [x] T033 [P][US1] `MyLoansPage` のテスト（履歴表示・空表示）を作成する in frontend/tests/
- [x] T034 [P][US3] `UserLoansPage` のテスト（ユーザー選択・履歴表示）を作成する in frontend/tests/
- [x] T035 [P][US2] `AddBookPage` のテスト（成功・重複エラー・入力エラー）を作成する in frontend/tests/
- [x] T036 [P][US4] `Layout` のロール別メニュー出し分けと `authService` の role のテストを作成する in frontend/tests/
- [x] T037 MSW モックハンドラに新 API を追加する in frontend/tests/mocks/

**Checkpoint**: `npm run test` と `npm run build`、`mvn test` がすべて成功すること

---

## Phase 6: 予約機能（追加要件 / US5・US6）

**目的**: 一般ユーザーの予約作成・キャンセルと、管理者の予約管理を実装する。

### DB
- [x] T038 [US5] `reservations` テーブル・部分ユニーク制約を作成する in db/migrations/V005__add_reservations.sql
- [x] T039 [US5] 予約シードを投入する in db/migrations/V006__seed_reservations.sql
- [x] T040 [P] V005/V006 を backend/src/main/resources/db/migration/ にも配置する

### バックエンド
- [x] T041 [US5] `Reservation` エンティティと `ReservationRepository` を作成する in backend/.../model/Reservation.java, repository/ReservationRepository.java
- [x] T042 [US5] `BookDetailResponse.CollectionInfo` に `collectionId` を追加し `BookService` を更新する
- [x] T043 [US5][US6] DTO（ReservationListResponse, CreateReservationRequest, UpdateReservationStatusRequest）と例外（ForbiddenOperationException, DuplicateReservationException）を作成する
- [x] T044 [US5][US6] `ReservationService`（create/cancel own/getMine/getAll/updateStatus）を作成する in backend/.../service/ReservationService.java
- [x] T045 [US5][US6] `ReservationController`（POST /me/DELETE/GET all/PATCH status）を作成する in backend/.../controller/ReservationController.java
- [x] T046 [US6] `SecurityConfig` に GET /api/reservations と PATCH /api/reservations/*/status の ADMIN 認可を追加する
- [x] T047 [US5][US6] `GlobalExceptionHandler` に 403（ForbiddenOperation）/409（DuplicateReservation）を追加する
- [x] T048 [P][US5][US6] `ReservationControllerTest`（作成・重複409・自身キャンセル・他人403・全件ADMIN/USER403・状態変更）を作成する

### フロントエンド
- [x] T049 [US5] 型（ReservationStatus, ReservationItem, ReservationListResponse, CreateReservationRequest）と `reservationService` を追加する
- [x] T050 [US5] 書籍詳細に「予約する」ボタン（蔵書単位）を追加する in frontend/src/components/BookDetail.tsx
- [x] T051 [US5] `MyReservationsPage`（自身の予約一覧＋キャンセル）を作成する
- [x] T052 [US6] `ReservationManagementPage`（全予約一覧＋状態変更、管理者）を作成する
- [x] T053 [US5][US6] `Layout`・`HomePage`・`App.tsx` に予約ルート/ナビ/カードを追加する
- [x] T054 [P] 予約ページ・サービスのテストと MSW ハンドラを追加する

**Checkpoint**: 予約の作成・キャンセル・管理が動作し、認可（一般↔管理者）が正しく強制されること

---

## 依存関係サマリー

- Phase 1（DB）→ Phase 2（認可基盤）→ Phase 3（API）→ Phase 4（UI）→ Phase 5（FE テスト）
- Phase 3 のテスト（T011〜T013）は各実装より先に作成（TDD）。
- [P] は同一フェーズ内で異なるファイルのため並列実行可能。
