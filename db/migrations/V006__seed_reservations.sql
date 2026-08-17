-- V006__seed_reservations.sql
-- 003-user-roles-loan-management（追加要件）— 予約の初期データ
-- user_id / collection_id は参照整合性のためサブクエリで解決する。
-- status: PENDING=予約中 / READY=貸出準備完了 / CANCELLED=キャンセル済 / COMPLETED=完了

INSERT INTO reservations (user_id, collection_id, reserved_at, status)
VALUES
    -- user01: 貸出中の (1,1) を予約中
    ((SELECT user_id FROM users WHERE username = 'user01'),
     (SELECT collection_id FROM collections WHERE library_id = 1 AND book_id = 1),
     DATE '2026-08-10', 'PENDING'),

    -- user02: (3,15) を貸出準備完了
    ((SELECT user_id FROM users WHERE username = 'user02'),
     (SELECT collection_id FROM collections WHERE library_id = 3 AND book_id = 15),
     DATE '2026-08-08', 'READY'),

    -- user03: (4,20) をキャンセル済
    ((SELECT user_id FROM users WHERE username = 'user03'),
     (SELECT collection_id FROM collections WHERE library_id = 4 AND book_id = 20),
     DATE '2026-08-01', 'CANCELLED'),

    -- user05: (7,45) を完了
    ((SELECT user_id FROM users WHERE username = 'user05'),
     (SELECT collection_id FROM collections WHERE library_id = 7 AND book_id = 45),
     DATE '2026-07-20', 'COMPLETED');
