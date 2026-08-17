-- V005__add_reservations.sql
-- 003-user-roles-loan-management（追加要件）— 予約テーブル作成

CREATE TABLE reservations (
    reservation_id SERIAL PRIMARY KEY,
    user_id        INTEGER NOT NULL,
    collection_id  INTEGER NOT NULL,
    reserved_at    DATE    NOT NULL DEFAULT CURRENT_DATE,
    status         VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    created_at     TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at     TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT fk_reservations_user
        FOREIGN KEY (user_id)       REFERENCES users       (user_id)       ON DELETE RESTRICT,
    CONSTRAINT fk_reservations_collection
        FOREIGN KEY (collection_id) REFERENCES collections (collection_id) ON DELETE RESTRICT,
    CONSTRAINT chk_reservations_status
        CHECK (status IN ('PENDING', 'READY', 'CANCELLED', 'COMPLETED'))
);

CREATE INDEX idx_reservations_user ON reservations (user_id);

-- 同一利用者・同一蔵書でアクティブな予約（PENDING/READY）は1件のみ
CREATE UNIQUE INDEX uq_reservations_active
    ON reservations (user_id, collection_id)
    WHERE status IN ('PENDING', 'READY');
