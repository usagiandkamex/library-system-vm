-- V001__create_tables.sql
-- サンプル市図書館書籍検索システム — テーブル定義
-- data-model.md に基づく

-- ─── 図書館テーブル ────────────────────────────────
CREATE TABLE libraries (
    library_id  SERIAL PRIMARY KEY,
    name        VARCHAR(100) NOT NULL,
    address     VARCHAR(200) NOT NULL,
    created_at  TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_libraries_name UNIQUE (name)
);

-- ─── 書籍テーブル ──────────────────────────────────
CREATE TABLE books (
    book_id        SERIAL PRIMARY KEY,
    isbn           VARCHAR(13) NOT NULL,
    title          VARCHAR(300) NOT NULL,
    author         VARCHAR(200) NOT NULL,
    publisher      VARCHAR(200) NOT NULL,
    published_year SMALLINT    NOT NULL,
    created_at     TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_books_isbn        UNIQUE (isbn),
    CONSTRAINT chk_books_isbn       CHECK (isbn ~ '^[0-9]{13}$'),
    CONSTRAINT chk_books_pub_year   CHECK (published_year >= 1000 AND published_year <= 2100)
);

-- 全文検索インデックス（タイトル）
CREATE INDEX idx_books_title_fts
    ON books USING GIN (to_tsvector('japanese', title));

-- 著者名前方一致インデックス
CREATE INDEX idx_books_author
    ON books (author);

-- ─── 蔵書テーブル ──────────────────────────────────
CREATE TABLE collections (
    collection_id SERIAL PRIMARY KEY,
    library_id    INTEGER NOT NULL,
    book_id       INTEGER NOT NULL,
    is_available  BOOLEAN NOT NULL DEFAULT TRUE,
    updated_at    TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_collections_lib_book UNIQUE (library_id, book_id),
    CONSTRAINT fk_collections_library
        FOREIGN KEY (library_id) REFERENCES libraries (library_id) ON DELETE RESTRICT,
    CONSTRAINT fk_collections_book
        FOREIGN KEY (book_id)    REFERENCES books     (book_id)    ON DELETE RESTRICT
);

-- ─── 利用者テーブル ────────────────────────────────
CREATE TABLE users (
    user_id       SERIAL PRIMARY KEY,
    username      VARCHAR(50)  NOT NULL,
    password_hash VARCHAR(60)  NOT NULL,
    created_at    TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    last_login_at TIMESTAMP WITH TIME ZONE,
    CONSTRAINT uq_users_username UNIQUE (username),
    CONSTRAINT chk_users_username
        CHECK (username ~ '^[a-zA-Z0-9_]{3,50}$'),
    CONSTRAINT chk_users_password_hash
        CHECK (password_hash ~ '^\$2[aby]\$')
);

CREATE INDEX idx_users_username ON users (username);
