-- 建立資料庫與資料表，資料和 ABAP 報表 ZCLAIM_BATCH 完全相同
CREATE DATABASE IF NOT EXISTS claim_review;          -- 建立資料庫
USE claim_review;                                    -- 切換資料庫
DROP TABLE IF EXISTS zclaim, zpolicy;                -- 刪掉舊表，方便重跑

CREATE TABLE zpolicy (                               -- 保單表（對應 ty_policy）
  policy_no  CHAR(10) PRIMARY KEY,                   -- 保單號碼，主鍵（對應 HASHED 的 UNIQUE KEY）
  product    CHAR(4)  NOT NULL,                      -- 險種：MED / LIFE
  insured    INT      NOT NULL,                      -- 保額
  deductible INT      NOT NULL,                      -- 自負額
  valid_from DATE     NOT NULL,                      -- 生效日
  valid_to   DATE     NOT NULL                       -- 到期日
);

CREATE TABLE zclaim (                                -- 理賠表（對應 ty_claim）
  claim_id   CHAR(10) PRIMARY KEY,                   -- 案件編號
  policy_no  CHAR(10) NOT NULL,                      -- 保單號碼
  event_date DATE     NOT NULL,                      -- 事故日
  amount     INT      NOT NULL                       -- 申請金額
);

INSERT INTO zpolicy VALUES                           -- 5 張保單
  ('P100','LIFE',300000,   0,'2025-01-01','2027-12-31'),  -- 壽險
  ('P101','MED' ,100000,2000,'2025-01-01','2027-12-31'),  -- 醫療險
  ('P102','MED' , 50000,1000,'2024-01-01','2025-12-31'),  -- 醫療險（已到期）
  ('P103','LIFE',500000,   0,'2026-01-01','2030-12-31'),  -- 壽險
  ('P104','MED' ,200000,5000,'2026-06-01','2029-12-31');  -- 醫療險（6 月才生效）

INSERT INTO zclaim VALUES                            -- 10 件理賠申請
  ('C001','P101','2026-11-05', 30000),               -- 一般醫療理賠
  ('C002','P101','2026-11-10', 80000),               -- 醫療大額
  ('C003','P100','2026-10-01',120000),               -- 壽險大額
  ('C004','P100','2026-09-15', 60000),               -- 一般壽險理賠
  ('C005','P102','2026-10-20', 20000),               -- 保單已到期
  ('C006','P103','2026-12-01',     0),               -- 金額為 0
  ('C007','P101','2026-11-15',150000),               -- 超過保額
  ('C008','P999','2026-11-01', 10000),               -- 保單不存在
  ('C009','P104','2026-05-10', 40000),               -- 事故在生效日前
  ('C010','P104','2026-11-30', 40000);               -- 一般醫療理賠
