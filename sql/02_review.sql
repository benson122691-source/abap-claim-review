-- 用一支 SQL 做出和 ABAP 相同的審核結果（把邏輯交給資料庫做 = Code Pushdown 的概念）
USE claim_review;                                    -- 切換資料庫

CREATE OR REPLACE VIEW v_claim_result AS             -- 建立檢視表，方便後面統計
SELECT c.claim_id,                                   -- 案件編號
       c.policy_no,                                  -- 保單號碼
       c.amount,                                     -- 申請金額
       CASE                                          -- 應給付金額（對應 3 條規則＋calc_payout）
         WHEN p.policy_no IS NULL THEN 0             -- 查無保單 → 0
         WHEN c.amount <= 0 THEN 0                   -- 規則 1 不通過 → 0
         WHEN c.event_date NOT BETWEEN p.valid_from AND p.valid_to THEN 0  -- 規則 2 不通過 → 0
         WHEN c.amount > p.insured THEN 0            -- 規則 3 不通過 → 0
         ELSE GREATEST(c.amount - p.deductible, 0)   -- 通過：扣自負額，最少 0
       END AS payout,
       CASE                                          -- 結果狀態（判斷順序和 ABAP 一樣）
         WHEN p.policy_no IS NULL THEN 'D'           -- 查無保單 → 拒絕
         WHEN c.amount <= 0 THEN 'D'                 -- 金額 ≤ 0 → 拒絕
         WHEN c.event_date NOT BETWEEN p.valid_from AND p.valid_to THEN 'D'  -- 不在有效期間 → 拒絕
         WHEN c.amount > p.insured THEN 'D'          -- 超過保額 → 拒絕
         WHEN GREATEST(c.amount - p.deductible, 0)   -- 給付金額
              > CASE p.product WHEN 'MED' THEN 50000 ELSE 100000 END       -- 超過該險種門檻（對應 review_limit）
              THEN 'R'                               -- → 主管覆核
         ELSE 'A'                                    -- 其他 → 核准
       END AS status,
       CASE                                          -- 原因說明（和 ABAP 的 reason 相同）
         WHEN p.policy_no IS NULL THEN '查無此保單'
         WHEN c.amount <= 0 THEN '理賠金額必須大於 0'
         WHEN c.event_date NOT BETWEEN p.valid_from AND p.valid_to THEN '事故日不在保單有效期間'
         WHEN c.amount > p.insured THEN '申請金額超過保額'
         WHEN GREATEST(c.amount - p.deductible, 0)
              > CASE p.product WHEN 'MED' THEN 50000 ELSE 100000 END
              THEN '大額案件，需主管覆核'
         ELSE '自動核准'
       END AS reason
  FROM zclaim AS c                                   -- 理賠表，別名 c
  LEFT JOIN zpolicy AS p                             -- LEFT JOIN：找不到保單的案件也要留下來
    ON p.policy_no = c.policy_no;                    -- 用保單號連接

SELECT * FROM v_claim_result                         -- 明細（對應 ABAP 的 ④ 輸出明細）
 ORDER BY status, claim_id;                          -- 依狀態、案件編號排序（對應 SORT）

SELECT status,                                       -- 統計（對應 ABAP 的 ⑤ 統計）
       COUNT(*)    AS cnt,                           -- 件數
       SUM(payout) AS total_payout                   -- 給付合計
  FROM v_claim_result
 GROUP BY status                                     -- 依狀態分組
 ORDER BY status;
