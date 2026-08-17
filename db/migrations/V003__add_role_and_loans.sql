-- V003__add_role_and_loans.sql
-- 003-user-roles-loan-management — ユーザーロール列追加と貸出履歴テーブル作成
-- data-model.md に基づく

-- ─── users にロール列を追加 ──────────────────────────
ALTER TABLE users
    ADD COLUMN role VARCHAR(20) NOT NULL DEFAULT 'USER';

ALTER TABLE users
    ADD CONSTRAINT chk_users_role CHECK (role IN ('USER', 'ADMIN'));

-- ─── 貸出履歴テーブル ────────────────────────────────
CREATE TABLE loans (
    loan_id       SERIAL PRIMARY KEY,
    user_id       INTEGER NOT NULL,
    collection_id INTEGER NOT NULL,
    borrowed_at   DATE    NOT NULL,
    due_date      DATE    NOT NULL,
    returned_at   DATE,
    status        VARCHAR(20) NOT NULL,
    created_at    TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_loans_user
        FOREIGN KEY (user_id)       REFERENCES users       (user_id)       ON DELETE RESTRICT,
    CONSTRAINT fk_loans_collection
        FOREIGN KEY (collection_id) REFERENCES collections (collection_id) ON DELETE RESTRICT,
    CONSTRAINT chk_loans_status CHECK (status IN ('BORROWED', 'RETURNED', 'OVERDUE')),
    CONSTRAINT chk_loans_due    CHECK (due_date >= borrowed_at)
);

-- 利用者ごとの履歴取得を高速化
CREATE INDEX idx_loans_user ON loans (user_id);
