-- 建立資料庫與資料表，資料和 ABAP 報表 ZCLAIM_BATCH 完全相同
CREATE DATABASE IF NOT EXISTS claim_review;          -- 建立資料庫
USE claim_review;                                    -- 切換資料庫
DROP VIEW IF EXISTS v_claim_result;                  -- 刪掉舊的檢視表，方便重跑
DROP TABLE IF EXISTS zclaim, zpolicy;                -- 刪掉舊表，方便重跑

CREATE TABLE zpolicy (                               -- 保單主檔（對應 ty_policy）
  policy_no CHAR(10) PRIMARY KEY,                    -- 保單號碼（對應 HASHED 的 UNIQUE KEY）
  product   CHAR(4)  NOT NULL,                       -- 商品代碼 1NHI
  daily_amt INT      NOT NULL,                       -- 每日可領金額
  eff_date  DATE     NOT NULL,                       -- 生效日
  valid_to  DATE     NOT NULL,                       -- 到期日
  status    CHAR(1)  NOT NULL                        -- A=有效、L=停效
);

CREATE TABLE zclaim (                                -- 理賠收件檔（對應 ty_claim）
  claim_id   CHAR(10) PRIMARY KEY,                   -- 案件編號
  policy_no  CHAR(10) NOT NULL,                      -- 保單號碼
  cause      CHAR(1)  NOT NULL,                      -- S=疾病、I=傷害
  diag_code  CHAR(8)  NOT NULL,                      -- 診斷碼
  hosp_id    CHAR(6)  NOT NULL,                      -- 醫院代碼
  admit_date DATE     NOT NULL,                      -- 入院日
  disch_date DATE     NOT NULL,                      -- 出院日
  icu_days   INT      NOT NULL DEFAULT 0,            -- 加護病房日數
  opd_visits INT      NOT NULL DEFAULT 0,            -- 住院前後門診次數
  excl_code  CHAR(4)  NOT NULL DEFAULT '',           -- 除外代碼
  docs       CHAR(4)  NOT NULL,                      -- 應備文件
  apply_date DATE     NOT NULL                       -- 文件收齊日
);

INSERT INTO zpolicy VALUES                           -- 4 張保單
  ('P201', '1NHI', 2000, '2025-01-01', '2035-12-31', 'A'),
  ('P202', '1NHI', 3000, '2026-11-01', '2036-10-31', 'A'),
  ('P203', '1NHI', 1000, '2020-01-01', '2029-12-31', 'L'),
  ('P204', '1NHI', 2000, '2023-01-01', '2033-12-31', 'A');

INSERT INTO zclaim VALUES                            -- 13 件住院理賠
  ('C001', 'P201', 'S', 'J18.9', 'H01', '2026-10-03', '2026-10-07', 0, 2, '',     'XXXX', '2026-10-15'),
  ('C002', 'P201', 'I', 'S72.0', 'H02', '2026-08-01', '2026-09-09', 3, 3, '',     'XXXX', '2026-09-20'),
  ('C003', 'P202', 'S', 'K35.8', 'H01', '2026-11-15', '2026-11-18', 0, 0, '',     'XXXX', '2026-11-25'),
  ('C004', 'P202', 'I', 'S06.0', 'H01', '2026-11-20', '2026-11-22', 0, 0, '',     'XXXX', '2026-12-05'),
  ('C005', 'P203', 'S', 'E11.9', 'H02', '2026-10-10', '2026-10-13', 0, 0, '',     'XXXX', '2026-10-20'),
  ('C006', 'P204', 'S', 'O80',   'H03', '2026-10-05', '2026-10-08', 0, 0, 'PREG', 'XXXX', '2026-10-15'),
  ('C007', 'P204', 'S', 'Z00.0', 'H03', '2026-11-10', '2026-11-11', 0, 0, 'CHEK', 'XXXX', '2026-11-18'),
  ('C008', 'P204', 'S', 'I21.9', 'H03', '2024-03-01', '2024-03-10', 0, 0, '',     'XXXX', '2026-11-20'),
  ('C009', 'P204', 'S', 'K80.2', 'H02', '2026-11-20', '2026-11-24', 0, 0, '',     'XX X', '2026-12-01'),
  ('C010', 'P201', 'S', 'J18.9', 'H01', '2026-10-18', '2026-11-12', 0, 1, '',     'XXXX', '2026-11-20'),
  ('C011', 'P201', 'S', 'A09',   'H01', '2026-12-01', '2026-11-28', 0, 0, '',     'XXXX', '2026-12-05'),
  ('C012', 'P999', 'S', 'J06.9', 'H01', '2026-11-01', '2026-11-03', 0, 0, '',     'XXXX', '2026-11-10'),
  ('C013', 'P204', 'I', 'S82.2', 'H03', '2026-11-01', '2026-11-03', 1, 4, '',     'XXXX', '2026-12-01');
