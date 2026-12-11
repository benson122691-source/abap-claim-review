-- 用 SQL 做出和 ABAP 相同的審核結果（把邏輯交給資料庫做 = Code Pushdown 的概念）
-- 需要 MySQL 8 或 MariaDB 10.2 以上（用到 CTE 和視窗函數）
USE claim_review;                                    -- 切換資料庫

CREATE OR REPLACE VIEW v_claim_result AS
WITH chk AS (                                        -- 第一步：跑審核規則（順序和 ABAP 的 add_rule 一樣）
  SELECT c.*, p.daily_amt,
         GREATEST(DATEDIFF(c.disch_date, c.admit_date) + 1, 0) AS hosp_days, -- 住院日數，含入院、出院當日
         CASE
           WHEN p.policy_no IS NULL THEN 'D|        |查無此保單'
           WHEN c.disch_date < c.admit_date THEN 'D|        |資料錯誤：出院日早於入院日'
           WHEN c.icu_days < 0 OR c.icu_days > DATEDIFF(c.disch_date, c.admit_date) + 1 OR c.opd_visits < 0
             THEN 'D|        |資料錯誤：加護病房日數或門診次數不合理'
           WHEN c.docs <> 'XXXX' THEN CONCAT('P|第24條|補件：', CONCAT_WS(' ',     -- 第24條：缺哪些文件
                  IF(SUBSTRING(c.docs, 1, 1) <> 'X', '申請書', NULL),
                  IF(SUBSTRING(c.docs, 2, 1) <> 'X', '保單', NULL),
                  IF(SUBSTRING(c.docs, 3, 1) <> 'X', '診斷書', NULL),
                  IF(SUBSTRING(c.docs, 4, 1) <> 'X', '身分證明', NULL)))
           WHEN p.status <> 'A' THEN 'D|        |保單停效中'
           WHEN c.admit_date NOT BETWEEN p.eff_date AND p.valid_to THEN 'D|        |入院日不在保單有效期間'
           WHEN c.apply_date > DATE_ADD(c.disch_date, INTERVAL 2 YEAR)            -- 第27條：2 年時效
             THEN CONCAT('D|第27條|超過請求權時效（期限 ', DATE_ADD(c.disch_date, INTERVAL 2 YEAR), '）')
           WHEN c.cause = 'S' AND c.admit_date < DATE_ADD(p.eff_date, INTERVAL 30 DAY) -- 第2條：等待期間
             THEN 'D|第2條|疾病等待期間內（生效後 30 日內）'
           WHEN c.excl_code = '' THEN 'OK'                                       -- 全部通過
           WHEN c.excl_code IN ('SELF','CRIM','DRUG','COSM','BDEF','CHEK','PREG','INFT')
             THEN CONCAT('D|第15條|除外責任：', CASE c.excl_code               -- 第15條：除外責任
                    WHEN 'SELF' THEN '被保險人故意行為（含自殺及自殺未遂）'
                    WHEN 'CRIM' THEN '被保險人犯罪行為'
                    WHEN 'DRUG' THEN '非法施用毒品'
                    WHEN 'COSM' THEN '美容手術、外科整型'
                    WHEN 'BDEF' THEN '外觀可見之天生畸形'
                    WHEN 'CHEK' THEN '健康檢查、療養等非以直接診治為目的'
                    WHEN 'PREG' THEN '懷孕、分娩及其併發症（非條款例外情形）'
                    WHEN 'INFT' THEN '不孕症、人工受孕或非治療目的之避孕絕育' END)
           ELSE CONCAT('R|        |除外代碼 ', c.excl_code, ' 無法判定，轉人工')
         END AS chk
    FROM zclaim AS c
    LEFT JOIN zpolicy AS p ON p.policy_no = c.policy_no
),
paid AS (                                            -- 第二步：通過的案件，判斷第13條合併住院
  SELECT chk.*,
         CASE WHEN DATEDIFF(admit_date, LAG(disch_date) OVER w) BETWEEN 0 AND 14  -- 同保單/診斷/醫院，14 日內再住院
              THEN 0 ELSE 1 END AS new_stay                                       -- 1 = 新的一次住院
    FROM chk
   WHERE chk = 'OK'
  WINDOW w AS (PARTITION BY policy_no, diag_code, hosp_id ORDER BY admit_date)
),
grp AS (                                             -- 第三步：把連續的住院編成同一組
  SELECT paid.*,
         SUM(new_stay) OVER (PARTITION BY policy_no, diag_code, hosp_id ORDER BY admit_date) AS stay_no
    FROM paid
),
calc AS (                                            -- 第四步：算之前已計入的日數
  SELECT grp.*,
         COALESCE(SUM(hosp_days) OVER (PARTITION BY policy_no, diag_code, hosp_id, stay_no ORDER BY admit_date
                                       ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 0) AS prior_days,
         FIRST_VALUE(claim_id) OVER (PARTITION BY policy_no, diag_code, hosp_id, stay_no ORDER BY admit_date) AS head_claim
    FROM grp
),
amt AS (                                             -- 第五步：算各項保險金
  SELECT calc.*,
         GREATEST(0, LEAST(hosp_days, 365 - prior_days)) AS counted,             -- 第14條：最多 365 日
         GREATEST(0, LEAST(GREATEST(0, LEAST(hosp_days, 365 - prior_days)), 30 - prior_days)) AS normal_days
    FROM calc
),
money AS (
  SELECT amt.*,
         normal_days * daily_amt + (counted - normal_days) * daily_amt * 2 AS day_amt, -- 第10條
         icu_days * daily_amt * 2                                         AS icu_amt, -- 第11條
         CAST(ROUND(opd_visits * daily_amt * 25 / 100) AS SIGNED)         AS opd_amt  -- 第12條（四捨五入到元，和 ABAP 一樣）
    FROM amt
)
SELECT m.claim_id, m.policy_no, m.hosp_days,                                     -- 通過規則的案件
       m.day_amt, m.icu_amt, m.opd_amt,
       m.day_amt + m.icu_amt + m.opd_amt AS total,
       CASE WHEN m.day_amt + m.icu_amt + m.opd_amt > 100000 THEN 'R'
            WHEN m.claim_id <> m.head_claim THEN 'R' ELSE 'A' END AS status,
       CASE WHEN m.day_amt + m.icu_amt + m.opd_amt > 100000 THEN ''
            WHEN m.claim_id <> m.head_claim THEN '第13條' ELSE '' END AS clause,
       CASE WHEN m.day_amt + m.icu_amt + m.opd_amt > 100000 THEN '給付超過 10 萬，轉人工覆核'
            WHEN m.claim_id <> m.head_claim THEN CONCAT('與 ', m.head_claim, ' 合併為同一次住院，需確認')
            ELSE '自動核准' END AS reason,
       DATE_ADD(m.apply_date, INTERVAL 15 DAY) AS due_date                        -- 第22條：15 日內給付
  FROM money AS m
UNION ALL
SELECT claim_id, policy_no, hosp_days, 0, 0, 0, 0,                              -- 沒通過規則的案件
       SUBSTRING_INDEX(chk, '|', 1),
       TRIM(SUBSTRING_INDEX(SUBSTRING_INDEX(chk, '|', 2), '|', -1)),
       SUBSTRING_INDEX(chk, '|', -1),
       NULL
  FROM chk
 WHERE chk <> 'OK';

SELECT * FROM v_claim_result ORDER BY claim_id;      -- 明細（對應 ABAP 的 ④）

SELECT status, COUNT(*) AS cnt, SUM(total) AS total  -- 統計（對應 ABAP 的 ⑤）
  FROM v_claim_result
 GROUP BY status
 ORDER BY status;
