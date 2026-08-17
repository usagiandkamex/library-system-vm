-- V004__seed_loans_and_admin.sql
-- 003-user-roles-loan-management — 管理者ユーザーと貸出履歴の初期データ
-- 貸出履歴は閲覧用のシードデータ（貸出・返却操作はスコープ外）

-- ─── 管理者ユーザー ──────────────────────────────────
-- password_hash は bcrypt(コストファクター12)の "Password@123" のハッシュ値（既存利用者と共通）
-- 実際の運用ではデプロイ後に個別のパスワードを設定すること
INSERT INTO users (username, password_hash, role) VALUES
    ('admin', '$2b$12$sdhbU1Ka5ux99/33PWpBluga.ESPcybDudqWFz35Q7L5b3wn6M8.K', 'ADMIN');

-- ─── 貸出履歴（シード）───────────────────────────────
-- user_id / collection_id は参照整合性のためサブクエリで解決する。
-- status: BORROWED=貸出中 / OVERDUE=延滞（返却期限超過・未返却） / RETURNED=返却済
INSERT INTO loans (user_id, collection_id, borrowed_at, due_date, returned_at, status)
VALUES
    -- user01: 貸出中1・延滞1・返却済2
    ((SELECT user_id FROM users WHERE username = 'user01'),
     (SELECT collection_id FROM collections WHERE library_id = 1 AND book_id = 1),
     DATE '2026-08-05', DATE '2026-08-19', NULL, 'BORROWED'),
    ((SELECT user_id FROM users WHERE username = 'user01'),
     (SELECT collection_id FROM collections WHERE library_id = 1 AND book_id = 5),
     DATE '2026-07-20', DATE '2026-08-03', NULL, 'OVERDUE'),
    ((SELECT user_id FROM users WHERE username = 'user01'),
     (SELECT collection_id FROM collections WHERE library_id = 1 AND book_id = 3),
     DATE '2026-06-01', DATE '2026-06-15', DATE '2026-06-10', 'RETURNED'),
    ((SELECT user_id FROM users WHERE username = 'user01'),
     (SELECT collection_id FROM collections WHERE library_id = 2 AND book_id = 8),
     DATE '2026-05-10', DATE '2026-05-24', DATE '2026-05-20', 'RETURNED'),

    -- user02: 貸出中1・返却済1
    ((SELECT user_id FROM users WHERE username = 'user02'),
     (SELECT collection_id FROM collections WHERE library_id = 2 AND book_id = 10),
     DATE '2026-08-10', DATE '2026-08-24', NULL, 'BORROWED'),
    ((SELECT user_id FROM users WHERE username = 'user02'),
     (SELECT collection_id FROM collections WHERE library_id = 3 AND book_id = 15),
     DATE '2026-07-01', DATE '2026-07-15', DATE '2026-07-14', 'RETURNED'),

    -- user03: 延滞1・返却済1
    ((SELECT user_id FROM users WHERE username = 'user03'),
     (SELECT collection_id FROM collections WHERE library_id = 4 AND book_id = 20),
     DATE '2026-07-15', DATE '2026-07-29', NULL, 'OVERDUE'),
    ((SELECT user_id FROM users WHERE username = 'user03'),
     (SELECT collection_id FROM collections WHERE library_id = 5 AND book_id = 25),
     DATE '2026-06-20', DATE '2026-07-04', DATE '2026-06-30', 'RETURNED'),

    -- user04: 貸出中1
    ((SELECT user_id FROM users WHERE username = 'user04'),
     (SELECT collection_id FROM collections WHERE library_id = 6 AND book_id = 30),
     DATE '2026-08-12', DATE '2026-08-26', NULL, 'BORROWED'),

    -- user05: 返却済2
    ((SELECT user_id FROM users WHERE username = 'user05'),
     (SELECT collection_id FROM collections WHERE library_id = 7 AND book_id = 45),
     DATE '2026-05-01', DATE '2026-05-15', DATE '2026-05-12', 'RETURNED'),
    ((SELECT user_id FROM users WHERE username = 'user05'),
     (SELECT collection_id FROM collections WHERE library_id = 8 AND book_id = 50),
     DATE '2026-06-05', DATE '2026-06-19', DATE '2026-06-18', 'RETURNED'),

    -- user06: 貸出中1
    ((SELECT user_id FROM users WHERE username = 'user06'),
     (SELECT collection_id FROM collections WHERE library_id = 9 AND book_id = 65),
     DATE '2026-08-01', DATE '2026-08-15', NULL, 'OVERDUE'),

    -- user07: 返却済1
    ((SELECT user_id FROM users WHERE username = 'user07'),
     (SELECT collection_id FROM collections WHERE library_id = 3 AND book_id = 18),
     DATE '2026-07-08', DATE '2026-07-22', DATE '2026-07-20', 'RETURNED');
