# Implementation Plan: ユーザーロールと貸出履歴管理

**Branch**: `003-user-roles-loan-management` | **Date**: 2026-08-17 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/003-user-roles-loan-management/spec.md`

## Summary

001 の図書館システムに、一般ユーザー（USER）と管理者ユーザー（ADMIN）の 2 ロールを導入する。
一般ユーザーは蔵書検索（001）と自身の貸出履歴閲覧、管理者はそれに加えて蔵書追加と他ユーザーの貸出履歴閲覧が可能。
`users` にロール列、`loans` テーブルを追加し、JWT の role クレームと SecurityConfig のパスベース認可でサーバー側の権限制御を強制する。
フロントエンドは MUI を導入し、ホームページを起点とした共通レイアウト・ロール別ナビゲーションで全ページを刷新する。
貸出履歴はシードデータで用意し、貸出・返却操作はスコープ外とする。
さらに追加要件として、一般ユーザーによる蔵書の予約作成・キャンセルと管理者による予約管理（全件閲覧・状態変更）を実装する。予約は `reservations` テーブルを新設し、実際の作成・状態変更を伴う機能として提供する（貸出履歴とは独立）。

## Technical Context

**Language/Version**: TypeScript 5.x（フロントエンド）、Java 21 LTS（バックエンド）

**Primary Dependencies**:
- フロントエンド: React 18、Vite、React Router、Axios、**MUI（@mui/material, @mui/icons-material, @emotion/react, @emotion/styled）**、Vitest、React Testing Library、MSW
- バックエンド: Spring Boot 3.x、Spring Security、Spring Data JPA、JJWT、JUnit 5、Testcontainers
- DB: PostgreSQL 16、Flyway

**Storage**: 001 と同一（PostgreSQL 16）。`users` 拡張・`loans` 追加のマイグレーションを V003／V004 で適用。

**Testing**:
- フロントエンド: Vitest + React Testing Library + MSW
- バックエンド: JUnit 5 + Spring Boot Test + Testcontainers（PostgreSQL）

**Target Platform**: 001 と同一（Azure、Ubuntu on VMSS/VM）

**Project Type**: Web application（SPA フロントエンド + REST API バックエンド）

**Constraints**: 001 の既存機能（書籍検索・認証）を破壊しない。認可はステートレス JWT + サーバー側で強制。

**Scale/Scope**: 一般ユーザー 10 名 + 管理者 1 名、書籍 100 冊（管理者による追加で拡張可）、貸出履歴はシード 15〜20 件程度。

## 意思決定（research.md 参照）

| 項目 | 決定 |
|------|------|
| ロール保持 | `users.role` 列（USER／ADMIN） |
| 認可情報の伝搬 | JWT の `role` クレーム → `ROLE_*` 権限 |
| 認可の強制 | SecurityConfig パスベース認可（`hasRole('ADMIN')`） |
| 貸出対象参照 | `loans.collection_id`（book+library を集約） |
| UI | MUI + デフォルト Material テーマ、共通 Layout |
| 貸出履歴 | シードデータ（閲覧のみ、貸出/返却はスコープ外） |
| 管理者 | 新規シードユーザー `admin`（ADMIN） |
| 予約 | `reservations` テーブル（collection_id 参照、任意の蔵書を予約可、status: PENDING/READY/CANCELLED/COMPLETED、作成・キャンセルは機能実装） |

## 実装フェーズ

1. **Phase 0（本ドキュメント群）**: spec / plan / research / data-model / contracts / tasks / adr / checklist
2. **Phase 1 — DB**: V003（`users.role` + `loans`）、V004（`admin` + 貸出履歴シード）を両マイグレーションフォルダに配置
3. **Phase 2 — バックエンド認可基盤**: `User.role`、`Loan`/`LoanRepository`、`JwtUtil` role クレーム、`JwtAuthFilter` 権限付与、`SecurityConfig` パスベース認可、`LoginResponse.role`
4. **Phase 3 — バックエンド API**: `LoanController`（`/loans/me`, `/loans/users`, `/loans/users/{id}`）、`BookController#POST /books`、関連 DTO/Service、例外ハンドラ（403/409）
5. **Phase 4 — フロントエンド（MUI）**: MUI 導入・ThemeProvider、`Layout`、`RequireAdmin`、`App.tsx` ルーティング刷新、`HomePage`/`MyLoansPage`/`UserLoansPage`/`AddBookPage`/`LogoutPage`、既存 3 ページ MUI 化、`loanService`・型追加
6. **Phase 5 — テスト**: バックエンド認可/Loan/POST books/JWT、フロントエンド 各ページ/Layout/MSW/authService
7. **Phase 6 — 予約機能（追加要件）**: `reservations`（V005/V006）、`Reservation`/`ReservationRepository`/`ReservationService`/`ReservationController`、`BookDetailResponse` に `collectionId`、`SecurityConfig`（全件閲覧・状態変更を ADMIN）、フロント（予約ボタン・`MyReservationsPage`・`ReservationManagementPage`）

## テスト戦略

- 001 の TDD 方針を踏襲。ユーザーストーリー単位でテストを先行させ、Red → Green で実装する。
- 認可テスト（USER が管理者 API を叩くと 403）を必須とする（SC-004）。

## 既存機能への影響

- `users` への列追加・`LoginResponse` へのフィールド追加は後方互換（既存クライアントは新フィールドを無視可能）。
- 001 のマイグレーション V001／V002 は変更しない。V003／V004（ロール・貸出）・V005／V006（予約）を追加のみ。
