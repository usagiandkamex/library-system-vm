# データモデル設計: サンプル市図書館書籍検索システム

**対象フィーチャー**: 001-library-book-search  
**作成日**: 2026-05-29  
**参照**: [spec.md](spec.md) / [research.md](research.md)

---

## エンティティ一覧

| エンティティ | テーブル名 | 説明 |
|------------|----------|------|
| 図書館 | `libraries` | サンプル市内の 10 図書館 |
| 書籍 | `books` | 管理対象の 100 冊の書籍 |
| 蔵書 | `collections` | 図書館と書籍の関係・貸出状況 |
| 利用者 | `users` | 認証対象の事前登録済み利用者（最大 10 名） |

---

## エンティティ詳細

### 図書館 (Library) — `libraries`

| カラム名 | 型 | 制約 | 説明 |
|---------|---|------|------|
| `library_id` | SERIAL | PK | 図書館識別子（自動採番） |
| `name` | VARCHAR(100) | NOT NULL | 図書館名（例：「サンプル市中央図書館」） |
| `address` | VARCHAR(200) | NOT NULL | 所在地住所 |
| `created_at` | TIMESTAMP WITH TIME ZONE | NOT NULL, DEFAULT NOW() | レコード作成日時 |

**制約**:
- `name` は一意でなければならない（UNIQUE 制約）
- レコード数は 10 件で固定（拡張性なし）

**関係**:
- `collections` テーブルとの 1:N 関係（1 館が複数の蔵書を持つ）

---

### 書籍 (Book) — `books`

| カラム名 | 型 | 制約 | 説明 |
|---------|---|------|------|
| `book_id` | SERIAL | PK | 書籍識別子（自動採番） |
| `isbn` | VARCHAR(13) | NOT NULL, UNIQUE | ISBN-13 形式 |
| `title` | VARCHAR(300) | NOT NULL | 書籍タイトル |
| `author` | VARCHAR(200) | NOT NULL | 著者名 |
| `publisher` | VARCHAR(200) | NOT NULL | 出版社名 |
| `published_year` | SMALLINT | NOT NULL | 出版年（西暦） |
| `created_at` | TIMESTAMP WITH TIME ZONE | NOT NULL, DEFAULT NOW() | レコード作成日時 |

**制約**:
- `isbn` は 13 桁の数字文字列でなければならない（CHECK 制約）
- `published_year` は 1000 以上かつ現在年以下でなければならない（CHECK 制約）
- レコード数は 100 件で固定（拡張性なし）

**インデックス**:
- `title` に対する全文検索インデックス（`GIN` インデックス with `to_tsvector`）
- `author` に対する BTREE インデックス（前方一致検索用）

**関係**:
- `collections` テーブルとの 1:N 関係（1 冊が複数館に所蔵される）

---

### 蔵書 (Collection) — `collections`

| カラム名 | 型 | 制約 | 説明 |
|---------|---|------|------|
| `collection_id` | SERIAL | PK | 蔵書識別子（自動採番） |
| `library_id` | INTEGER | NOT NULL, FK → libraries.library_id | 所蔵図書館 |
| `book_id` | INTEGER | NOT NULL, FK → books.book_id | 所蔵書籍 |
| `is_available` | BOOLEAN | NOT NULL, DEFAULT TRUE | 貸出可否（TRUE: 貸出可、FALSE: 貸出中） |
| `updated_at` | TIMESTAMP WITH TIME ZONE | NOT NULL, DEFAULT NOW() | 最終更新日時（貸出状況変更時に更新） |

**制約**:
- `(library_id, book_id)` の組み合わせは一意でなければならない（UNIQUE 制約）
- `library_id` は存在する `libraries.library_id` を参照しなければならない（FK + ON DELETE RESTRICT）
- `book_id` は存在する `books.book_id` を参照しなければならない（FK + ON DELETE RESTRICT）

**MVP スコープ**:
- MVP では `is_available` は参照のみ。貸出・返却・予約による更新は MVP スコープ外。

**関係**:
- `libraries` との N:1 関係
- `books` との N:1 関係

---

### 利用者 (User) — `users`

| カラム名 | 型 | 制約 | 説明 |
|---------|---|------|------|
| `user_id` | SERIAL | PK | 利用者識別子（自動採番） |
| `username` | VARCHAR(50) | NOT NULL, UNIQUE | ログイン ID（英数字・アンダースコアのみ） |
| `password_hash` | VARCHAR(60) | NOT NULL | bcrypt ハッシュ済みパスワード |
| `created_at` | TIMESTAMP WITH TIME ZONE | NOT NULL, DEFAULT NOW() | アカウント作成日時 |
| `last_login_at` | TIMESTAMP WITH TIME ZONE | NULL | 最終ログイン日時（ログイン成功時に更新） |

**制約**:
- `username` は 3〜50 文字の英数字またはアンダースコアでなければならない（CHECK 制約）
- `password_hash` は bcrypt 形式（`$2a$` から始まる 60 文字）でなければならない
- レコード数は 10 件で固定（拡張性なし）
- 利用者の自己登録は MVP スコープ外。運用担当者が直接 DB にレコードを挿入する。

**セキュリティ**:
- パスワードは平文で保存しない。必ず bcrypt（コストファクター 12）でハッシュ化する。
- `username` 検索にインデックスを設ける（ログイン時の検索性能のため）

---

## エンティティ関係図

```
libraries (10件)          books (100件)
┌─────────────┐          ┌──────────────┐
│ library_id  │◄────┐    │ book_id      │
│ name        │     │    │ isbn         │
│ address     │     │    │ title        │
│ created_at  │     │    │ author       │
└─────────────┘     │    │ publisher    │
                    │    │ published_year│
                    │    │ created_at   │
           collections   └──────┬───────┘
          ┌───────────┐         │
          │collection_id│        │
          │library_id ├─┘   ┌───┘
          │book_id    ├─────┘
          │is_available│
          │updated_at │
          └───────────┘

users (最大10件)
┌───────────────┐
│ user_id       │  ※ collections との直接関係なし
│ username      │    （MVP では貸出管理なし）
│ password_hash │
│ created_at    │
│ last_login_at │
└───────────────┘
```

---

## マイグレーション計画

| ファイル | 内容 |
|---------|------|
| `db/migrations/V001__create_tables.sql` | テーブル・インデックス・制約の作成 |
| `db/migrations/V002__seed_data.sql` | 図書館10件・書籍100件・蔵書データ・利用者10名の初期データ投入 |

マイグレーションは Flyway を使用してバックエンド起動時に自動適用する。

---

## 状態遷移

### 蔵書の貸出状況（is_available）

```
[ TRUE: 貸出可 ] ──(貸出処理・MVPスコープ外)──► [ FALSE: 貸出中 ]
[ FALSE: 貸出中 ] ──(返却処理・MVPスコープ外)──► [ TRUE: 貸出可 ]
```

MVP では `is_available` の値は初期データで設定し、変更操作は提供しない。
