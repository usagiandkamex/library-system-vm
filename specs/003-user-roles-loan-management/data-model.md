# データモデル設計: ユーザーロールと貸出履歴管理

**対象フィーチャー**: 003-user-roles-loan-management
**作成日**: 2026-08-17
**参照**: [spec.md](spec.md) / [research.md](research.md) / [001 data-model.md](../001-library-book-search/data-model.md)

---

## 変更概要

001 のデータモデルに対し、以下を追加する。

| 変更 | 対象 | 内容 |
|------|------|------|
| 列追加 | `users` | `role` 列（USER／ADMIN） |
| テーブル追加 | `loans` | 利用者ごとの貸出履歴 |
| テーブル追加 | `reservations` | 利用者ごとの予約 |
| データ追加 | `users` | 管理者専用ユーザー `admin` |
| データ追加 | `loans` | 貸出履歴のシードデータ |
| データ追加 | `reservations` | 予約のシードデータ |

`libraries` / `books` / `collections` は 001 のまま変更しない。

---

## エンティティ詳細

### 利用者 (User) — `users`（拡張）

001 の定義に以下の列を追加する。

| カラム名 | 型 | 制約 | 説明 |
|---------|---|------|------|
| `role` | VARCHAR(20) | NOT NULL, DEFAULT `'USER'`, CHECK (`role IN ('USER','ADMIN')`) | 利用者ロール |

**制約**:
- `role` は `USER` または `ADMIN` のいずれか。
- 既存 user01〜10 は DEFAULT により `USER` となる。管理者は別途 `admin` を投入する。

---

### 貸出 (Loan) — `loans`（新規）

| カラム名 | 型 | 制約 | 説明 |
|---------|---|------|------|
| `loan_id` | SERIAL | PK | 貸出識別子（自動採番） |
| `user_id` | INTEGER | NOT NULL, FK → users.user_id | 借りた利用者 |
| `collection_id` | INTEGER | NOT NULL, FK → collections.collection_id | 貸出対象の蔵書（図書館＋書籍を集約） |
| `borrowed_at` | DATE | NOT NULL | 貸出日 |
| `due_date` | DATE | NOT NULL | 返却期限 |
| `returned_at` | DATE | NULL | 返却日（未返却時は NULL） |
| `status` | VARCHAR(20) | NOT NULL, CHECK (`status IN ('BORROWED','RETURNED','OVERDUE')`) | 状態 |
| `created_at` | TIMESTAMP WITH TIME ZONE | NOT NULL, DEFAULT NOW() | レコード作成日時 |

**制約**:
- `user_id` は存在する `users.user_id` を参照（FK + ON DELETE RESTRICT）。
- `collection_id` は存在する `collections.collection_id` を参照（FK + ON DELETE RESTRICT）。`collections` 経由で書籍タイトルと図書館名を取得する。
- `due_date >= borrowed_at`。
- `returned_at` が非 NULL のとき `status = 'RETURNED'`。

**設計判断（collection_id 参照）**:
- 貸出対象は「どの図書館のどの書籍か」を一意に示すため、`book_id` と `library_id` を個別に持たず `collections` を参照する。表示に必要なタイトル・図書館名は JOIN で取得する。

**インデックス**:
- `user_id` に対する BTREE インデックス（履歴取得の検索性能のため）。

**関係**:
- `users` との N:1 関係。
- `collections` との N:1 関係。

**スコープ**:
- 本フィーチャーでは `loans` は参照のみ。貸出・返却操作による挿入・更新はスコープ外で、値は初期データで設定する。

---

### 予約 (Reservation) — `reservations`（新規）

| カラム名 | 型 | 制約 | 説明 |
|---------|---|------|------|
| `reservation_id` | SERIAL | PK | 予約識別子（自動採番） |
| `user_id` | INTEGER | NOT NULL, FK → users.user_id | 予約した利用者 |
| `collection_id` | INTEGER | NOT NULL, FK → collections.collection_id | 予約対象の蔵書（図書館＋書籍を集約） |
| `reserved_at` | DATE | NOT NULL, DEFAULT CURRENT_DATE | 予約日 |
| `status` | VARCHAR(20) | NOT NULL, DEFAULT 'PENDING', CHECK (`status IN ('PENDING','READY','CANCELLED','COMPLETED')`) | 状態 |
| `created_at` | TIMESTAMP WITH TIME ZONE | NOT NULL, DEFAULT NOW() | レコード作成日時 |
| `updated_at` | TIMESTAMP WITH TIME ZONE | NOT NULL, DEFAULT NOW() | 最終更新日時（状態変更時に更新） |

**制約**:
- `user_id` は存在する `users.user_id` を参照（FK + ON DELETE RESTRICT）。
- `collection_id` は存在する `collections.collection_id` を参照（FK + ON DELETE RESTRICT）。任意の蔵書が予約対象（`is_available` に依存しない）。
- **部分ユニーク制約**: 同一 `(user_id, collection_id)` で `status IN ('PENDING','READY')` の予約は 1 件のみ（重複予約防止）。

**状態の意味**: PENDING=予約中 / READY=貸出準備完了 / CANCELLED=キャンセル済 / COMPLETED=完了。

**関係**:
- `users` との N:1 関係。
- `collections` との N:1 関係。

**操作権限**:
- 一般ユーザー: 作成（PENDING）・自身のキャンセル（→CANCELLED）・自身の一覧閲覧。
- 管理者: 全予約の閲覧・状態変更。

**追記**: 予約を書籍詳細から行うため、`GET /api/books/{bookId}` の応答の各所蔵館に `collectionId` を含める。

---

## エンティティ関係図

```
users (11件: 一般10 + 管理者1)        collections (001)
┌───────────────┐                    ┌──────────────┐
│ user_id       │◄────┐              │ collection_id│◄────┐
│ username      │     │              │ library_id   │     │
│ password_hash │     │              │ book_id      │     │
│ role (NEW)    │     │              │ is_available │     │
│ created_at    │     │              │ updated_at   │     │
│ last_login_at │     │              └──────────────┘     │
└───────────────┘     │                                   │
                      │        loans (NEW)                │
                      │       ┌──────────────┐            │
                      └───────┤ user_id      │            │
                              │ collection_id├────────────┘
                              │ loan_id (PK) │
                              │ borrowed_at  │
                              │ due_date     │
                              │ returned_at  │
                              │ status       │
                              │ created_at   │
                              └──────────────┘
```

---

## マイグレーション計画

| ファイル | 内容 |
|---------|------|
| `V003__add_role_and_loans.sql` | `users.role` 列追加、`loans` テーブル・インデックス・制約の作成 |
| `V004__seed_loans_and_admin.sql` | 管理者ユーザー `admin` の投入、貸出履歴シードデータの投入 |
| `V005__add_reservations.sql` | `reservations` テーブル・インデックス・部分ユニーク制約の作成 |
| `V006__seed_reservations.sql` | 予約シードデータの投入 |

- マイグレーションは Flyway でバックエンド起動時に自動適用する。
- `db/migrations/` と `backend/src/main/resources/db/migration/` の**両方**に同一内容で配置する（既存の運用に合わせる）。

---

## 状態遷移

### 貸出の状態（status）

```
[ BORROWED: 貸出中 ] ──(返却期限超過)──► [ OVERDUE: 延滞 ]
[ BORROWED: 貸出中 ] ──(返却・スコープ外)──► [ RETURNED: 返却済 ]
[ OVERDUE: 延滞 ]   ──(返却・スコープ外)──► [ RETURNED: 返却済 ]
```

本フィーチャーでは `status` の値は初期データで設定し、遷移を起こす操作は提供しない。
`RETURNED` は `returned_at` を持ち、`BORROWED`／`OVERDUE` は `returned_at = NULL`。
