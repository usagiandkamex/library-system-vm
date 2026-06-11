# REST API コントラクト: サンプル市図書館書籍検索システム

**対象フィーチャー**: 001-library-book-search  
**作成日**: 2026-05-29  
**参照**: [spec.md](../spec.md) / [data-model.md](../data-model.md)

---

## 共通事項

### ベース URL

```
https://{application-gateway-fqdn}/api
```

### HTTPS 強制（FR-010）

**すべての API 通信は HTTPS で行わなければならない。**
HTTP でのリクエストは Application Gateway のリダイレクトルールにより HTTPS へ強制リダイレクトする。
特にログインエンドポイント（`POST /api/auth/login`）は機密情報（ID/PW）を送信するため、
TLS 暗号化なしのリクエストを必ず拒否する。

### 認証

認証が必要なエンドポイントは `Authorization` ヘッダーに JWT を付与する。

```
Authorization: Bearer <JWT_TOKEN>
```

### 共通レスポンスヘッダー

```
Content-Type: application/json; charset=UTF-8
```

### エラーレスポンス形式

```json
{
  "error": "<ERROR_CODE>",
  "message": "<human-readable message（日本語）>"
}
```

### HTTP ステータスコード

| コード | 意味 |
|-------|------|
| 200 | 成功 |
| 204 | 成功（レスポンスボディなし） |
| 400 | リクエスト不正 |
| 401 | 認証失敗または未認証 |
| 404 | リソースが見つからない |
| 500 | サーバー内部エラー |

---

## エンドポイント一覧

| メソッド | パス | 認証要否 | 説明 |
|--------|------|---------|------|
| POST | `/api/auth/login` | 不要 | ログイン |
| POST | `/api/auth/logout` | 必要 | ログアウト |
| GET | `/api/books/search` | 必要 | 書籍キーワード検索 |
| GET | `/api/books/{bookId}` | 必要 | 書籍詳細取得 |

---

## 認証エンドポイント

### POST /api/auth/login

ユーザー名とパスワードで認証し、JWT トークンを取得する。

**認証**: 不要

**リクエスト**:

```json
{
  "username": "string",   // 必須 / 3〜50文字の英数字・アンダースコア
  "password": "string"    // 必須 / 1文字以上
}
```

**レスポンス 200 OK**:

```json
{
  "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "expiresAt": "2026-05-29T10:00:00Z"   // ISO 8601 形式
}
```

**レスポンス 400 Bad Request**（入力値不正）:

```json
{
  "error": "INVALID_REQUEST",
  "message": "ユーザー名またはパスワードの形式が正しくありません。"
}
```

**レスポンス 401 Unauthorized**（認証失敗）:

```json
{
  "error": "INVALID_CREDENTIALS",
  "message": "IDまたはパスワードが正しくありません。"
}
```

> **セキュリティ注記**: 401 レスポンスは「ID が存在しない場合」「パスワードが誤っている場合」のいずれも同一のレスポンスを返す（SC-005 準拠）。

---

### POST /api/auth/logout

JWT セッションを無効化してログアウトする。

**認証**: 必要（`Authorization: Bearer <token>`）

**リクエストボディ**: なし

**レスポンス 204 No Content**: ログアウト成功

**レスポンス 401 Unauthorized**（トークン不正・期限切れ）:

```json
{
  "error": "UNAUTHORIZED",
  "message": "認証情報が無効です。再度ログインしてください。"
}
```

---

## 書籍エンドポイント

### GET /api/books/search

キーワードで書籍を検索する。タイトルまたは著者名に対する部分一致検索を行う。

**認証**: 必要

**クエリパラメーター**:

| パラメーター | 型 | 必須 | 説明 |
|------------|---|------|------|
| `q` | string | 必須 | 検索キーワード（1文字以上、100文字以内） |

**リクエスト例**:

```
GET /api/books/search?q=夏目漱石
Authorization: Bearer eyJhbGciOi...
```

**レスポンス 200 OK**:

```json
{
  "totalCount": 3,
  "books": [
    {
      "bookId": 1,
      "title": "吾輩は猫である",
      "author": "夏目漱石",
      "publisher": "岩波書店",
      "publishedYear": 1905,
      "libraries": [
        {
          "libraryId": 1,
          "libraryName": "サンプル市中央図書館",
          "isAvailable": true
        },
        {
          "libraryId": 3,
          "libraryName": "サンプル市北区図書館",
          "isAvailable": false
        }
      ]
    }
  ]
}
```

> 検索結果が 0 件の場合は `totalCount: 0`、`books: []` を返す（404 ではない）。

**レスポンス 400 Bad Request**（クエリパラメーター不正）:

```json
{
  "error": "INVALID_QUERY",
  "message": "検索キーワードを入力してください（1〜100文字）。"
}
```

**レスポンス 401 Unauthorized**:

```json
{
  "error": "UNAUTHORIZED",
  "message": "認証情報が無効です。再度ログインしてください。"
}
```

---

### GET /api/books/{bookId}

書籍 ID を指定して書籍の詳細情報と全所蔵館一覧を取得する。

**認証**: 必要

**パスパラメーター**:

| パラメーター | 型 | 説明 |
|------------|---|------|
| `bookId` | integer | 書籍識別子（正の整数） |

**リクエスト例**:

```
GET /api/books/1
Authorization: Bearer eyJhbGciOi...
```

**レスポンス 200 OK**:

```json
{
  "bookId": 1,
  "isbn": "9784000000001",
  "title": "吾輩は猫である",
  "author": "夏目漱石",
  "publisher": "岩波書店",
  "publishedYear": 1905,
  "collections": [
    {
      "libraryId": 1,
      "libraryName": "サンプル市中央図書館",
      "libraryAddress": "サンプル市中央区図書館通り1-1",
      "isAvailable": true
    },
    {
      "libraryId": 3,
      "libraryName": "サンプル市北区図書館",
      "libraryAddress": "サンプル市北区緑町2-5",
      "isAvailable": false
    }
  ]
}
```

**レスポンス 401 Unauthorized**:

```json
{
  "error": "UNAUTHORIZED",
  "message": "認証情報が無効です。再度ログインしてください。"
}
```

**レスポンス 404 Not Found**:

```json
{
  "error": "BOOK_NOT_FOUND",
  "message": "指定された書籍が見つかりません。"
}
```

---

## フロントエンドとの通信フロー

```
[ブラウザ]
    │
    │ HTTPS（443）
    ▼
[Azure Firewall]  ← ハブ VNet内 / HTTPS インバウンドのみ許可（FR-009）
    │
    │ HTTPS / UDR 経由でスポーク VNet へ
    ▼
[Application Gateway]  ← スポーク VNet内 / SSL 終端
    │
    ├─ /api/* → バックエンド VMSS Internal LB へプロキシ
    └─ それ以外 → フロントエンド VMSS（nginx 静的ファイル配信）へ
    │
    ├─► [フロントエンド VMSS] ← React SPA (nginx)
    └─► [バックエンド VMSS]  ← Spring Boot REST API
              │
              │ JDBC (PostgreSQL プロトコル)
              ▼
         [DB Internal LB] → [PostgreSQL primary VM]
                           → [PostgreSQL replica VM]（フェイルオーバー時）
```
