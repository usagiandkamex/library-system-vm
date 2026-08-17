# REST API コントラクト: ユーザーロールと貸出履歴管理

**対象フィーチャー**: 003-user-roles-loan-management
**作成日**: 2026-08-17
**参照**: [spec.md](../spec.md) / [data-model.md](../data-model.md) / [001 api.md](../../001-library-book-search/contracts/api.md)

---

## 共通事項

001 の共通事項（ベース URL・HTTPS 強制・`Authorization: Bearer <JWT>`・エラー形式）を踏襲する。
本フィーチャーでは認可失敗時のステータスコード **403 Forbidden** を追加で用いる。

### HTTP ステータスコード（追加分）

| コード | 意味 |
|-------|------|
| 201 | 作成成功 |
| 403 | 認可失敗（認証済みだが権限不足） |
| 409 | 競合（ISBN 重複など） |

### ロールと認可

- JWT には `role` クレーム（`USER` または `ADMIN`）を含む。
- 管理者専用エンドポイントは `ROLE_ADMIN` を要求し、権限不足の場合 403 を返す。

---

## エンドポイント一覧（本フィーチャーの追加・変更）

| メソッド | パス | 認証 | ロール | 説明 |
|--------|------|------|--------|------|
| POST | `/api/auth/login` | 不要 | - | ログイン（レスポンスに `role` を追加） |
| GET | `/api/loans/me` | 必要 | USER/ADMIN | 自身の貸出履歴取得 |
| GET | `/api/loans/users` | 必要 | ADMIN | 利用者一覧取得（履歴閲覧対象の選択用） |
| GET | `/api/loans/users/{userId}` | 必要 | ADMIN | 指定利用者の貸出履歴取得 |
| POST | `/api/books` | 必要 | ADMIN | 蔵書（書籍）追加 |
| POST | `/api/reservations` | 必要 | USER/ADMIN | 予約作成 |
| GET | `/api/reservations/me` | 必要 | USER/ADMIN | 自身の予約一覧取得 |
| DELETE | `/api/reservations/{id}` | 必要 | USER/ADMIN | 自身の予約をキャンセル |
| GET | `/api/reservations` | 必要 | ADMIN | 全予約一覧取得 |
| PATCH | `/api/reservations/{id}/status` | 必要 | ADMIN | 予約の状態変更 |

001 の `GET /api/books/search` は変更なし。`GET /api/books/{bookId}` は各所蔵館に `collectionId` を追加（予約用）。

---

## 認証エンドポイント（変更）

### POST /api/auth/login

**変更点**: レスポンスに `role` を追加する。

**レスポンス 200 OK**:

```json
{
  "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "expiresAt": "2026-08-17T10:00:00Z",
  "role": "ADMIN"
}
```

- `role`: `"USER"` または `"ADMIN"`。フロントエンドのメニュー出し分けに用いる（認可の最終判定はサーバー側）。
- 認証失敗時の挙動（401・SC-005）は 001 と同一。

---

## 貸出履歴エンドポイント

### GET /api/loans/me

認証中の利用者自身の貸出履歴を取得する。

**認証**: 必要 / **ロール**: USER・ADMIN

**レスポンス 200 OK**:

```json
{
  "totalCount": 2,
  "loans": [
    {
      "loanId": 10,
      "bookId": 1,
      "title": "吾輩は猫である",
      "libraryId": 1,
      "libraryName": "サンプル市中央図書館",
      "borrowedAt": "2026-07-01",
      "dueDate": "2026-07-15",
      "returnedAt": null,
      "status": "BORROWED"
    },
    {
      "loanId": 4,
      "bookId": 5,
      "title": "こころ",
      "libraryId": 1,
      "libraryName": "サンプル市中央図書館",
      "borrowedAt": "2026-06-01",
      "dueDate": "2026-06-15",
      "returnedAt": "2026-06-10",
      "status": "RETURNED"
    }
  ]
}
```

- 履歴が 0 件の場合は `totalCount: 0`、`loans: []` を返す。
- `status`: `BORROWED`（貸出中）／`RETURNED`（返却済）／`OVERDUE`（延滞）。

---

### GET /api/loans/users

管理者が履歴閲覧対象を選択するための利用者一覧を取得する。

**認証**: 必要 / **ロール**: ADMIN

**レスポンス 200 OK**:

```json
{
  "users": [
    { "userId": 2, "username": "user01", "role": "USER" },
    { "userId": 3, "username": "user02", "role": "USER" }
  ]
}
```

**レスポンス 403 Forbidden**（一般ユーザーがアクセス）:

```json
{
  "error": "FORBIDDEN",
  "message": "この操作を行う権限がありません。"
}
```

---

### GET /api/loans/users/{userId}

管理者が指定した利用者の貸出履歴を取得する。

**認証**: 必要 / **ロール**: ADMIN

**パスパラメーター**:

| パラメーター | 型 | 説明 |
|------------|---|------|
| `userId` | integer | 対象利用者の ID |

**レスポンス 200 OK**: `GET /api/loans/me` と同一のスキーマ（`totalCount` + `loans[]`）。

**レスポンス 403 Forbidden**（一般ユーザーがアクセス）: 上記と同一。

**レスポンス 404 Not Found**（利用者が存在しない）:

```json
{
  "error": "USER_NOT_FOUND",
  "message": "指定された利用者が見つかりません。"
}
```

---

## 蔵書エンドポイント

### POST /api/books

管理者が新しい書籍を蔵書マスタに追加する。

**認証**: 必要 / **ロール**: ADMIN

**リクエスト**:

```json
{
  "isbn": "9784000000101",
  "title": "新しい本",
  "author": "著者名",
  "publisher": "出版社名",
  "publishedYear": 2026
}
```

| フィールド | 型 | 必須 | 制約 |
|----------|---|------|------|
| `isbn` | string | 必須 | 13 桁の数字、一意 |
| `title` | string | 必須 | 1〜300 文字 |
| `author` | string | 必須 | 1〜200 文字 |
| `publisher` | string | 必須 | 1〜200 文字 |
| `publishedYear` | integer | 必須 | 1000〜2100 |

**レスポンス 201 Created**:

```json
{
  "bookId": 101,
  "isbn": "9784000000101",
  "title": "新しい本",
  "author": "著者名",
  "publisher": "出版社名",
  "publishedYear": 2026
}
```

**レスポンス 400 Bad Request**（入力値不正）:

```json
{
  "error": "INVALID_REQUEST",
  "message": "入力内容に誤りがあります。"
}
```

**レスポンス 403 Forbidden**（一般ユーザーがアクセス）:

```json
{
  "error": "FORBIDDEN",
  "message": "この操作を行う権限がありません。"
}
```

**レスポンス 409 Conflict**（ISBN 重複）:

```json
{
  "error": "DUPLICATE_ISBN",
  "message": "指定された ISBN の書籍は既に登録されています。"
}
```

---

## 予約エンドポイント

### POST /api/reservations

任意の蔵書（図書館×書籍）に対して予約を作成する。

**認証**: 必要 / **ロール**: USER・ADMIN

**リクエスト**:

```json
{ "collectionId": 12 }
```

**レスポンス 201 Created**:

```json
{
  "reservationId": 5,
  "userId": 2,
  "username": "user01",
  "collectionId": 12,
  "bookId": 1,
  "title": "吾輩は猫である",
  "libraryId": 1,
  "libraryName": "サンプル市中央図書館",
  "reservedAt": "2026-08-17",
  "status": "PENDING"
}
```

**レスポンス 400 Bad Request**（collectionId 未指定） / **404 Not Found**（蔵書が存在しない）。

**レスポンス 409 Conflict**（重複予約）:

```json
{ "error": "DUPLICATE_RESERVATION", "message": "この蔵書は既に予約済みです。" }
```

---

### GET /api/reservations/me

認証中の利用者自身の予約一覧を取得する。

**認証**: 必要 / **ロール**: USER・ADMIN

**レスポンス 200 OK**: `{ totalCount, reservations[] }`（各要素は POST のレスポンスと同一スキーマ）。件数 0 は `totalCount: 0`、`reservations: []`。

---

### DELETE /api/reservations/{reservationId}

自身の予約をキャンセル（状態を CANCELLED に）する。

**認証**: 必要 / **ロール**: USER・ADMIN（自身の予約のみ）

**レスポンス 204 No Content**: キャンセル成功。

**レスポンス 403 Forbidden**（他の利用者の予約） / **404 Not Found**（予約が存在しない）。

---

### GET /api/reservations

全利用者の予約を一覧取得する（管理者用）。

**認証**: 必要 / **ロール**: ADMIN

**レスポンス 200 OK**: `{ totalCount, reservations[] }`。**403 Forbidden**（一般ユーザー）。

---

### PATCH /api/reservations/{reservationId}/status

予約の状態を変更する（管理者用）。

**認証**: 必要 / **ロール**: ADMIN

**リクエスト**:

```json
{ "status": "READY" }
```

- `status`: `PENDING` / `READY` / `CANCELLED` / `COMPLETED` のいずれか。

**レスポンス 200 OK**: 更新後の予約（POST と同一スキーマ）。**400**（不正な status） / **403**（一般ユーザー） / **404**（予約なし）。
