REPORT zclaim_batch.                                  " 住院日額理賠批次審核：一次審核一批住院理賠申請

DATA lt_policies TYPE zif_claim_types=>tt_policy.     " 保單內表
DATA lt_claims TYPE zif_claim_types=>tt_claim.        " 理賠內表

" ① 準備資料。實際在 SAP 會用 SELECT 從保單主檔、理賠收件檔撈，這裡用 VALUE 模擬
lt_policies = VALUE #(                                " 4 張住院日額保單（商品 1NHI）
  ( policy_no = 'P201' product = '1NHI' daily_amt = 2000 eff_date = '20250101' valid_to = '20351231' status = 'A' ) " 有效
  ( policy_no = 'P202' product = '1NHI' daily_amt = 3000 eff_date = '20261101' valid_to = '20361031' status = 'A' ) " 11/1 剛生效
  ( policy_no = 'P203' product = '1NHI' daily_amt = 1000 eff_date = '20200101' valid_to = '20291231' status = 'L' ) " 停效
  ( policy_no = 'P204' product = '1NHI' daily_amt = 2000 eff_date = '20230101' valid_to = '20331231' status = 'A' ) ). " 有效

lt_claims = VALUE #(                                  " 13 件住院理賠申請
  ( claim_id = 'C001' policy_no = 'P201' cause = 'S' diag_code = 'J18.9' hosp_id = 'H01' admit_date = '20261003' disch_date = '20261007'
    opd_visits = 2 docs = 'XXXX' apply_date = '20261015' )                       " 肺炎住院 5 天
  ( claim_id = 'C002' policy_no = 'P201' cause = 'I' diag_code = 'S72.0' hosp_id = 'H02' admit_date = '20260801' disch_date = '20260909'
    icu_days = 3 opd_visits = 3 docs = 'XXXX' apply_date = '20260920' )          " 車禍骨折住院 40 天、加護病房 3 天
  ( claim_id = 'C003' policy_no = 'P202' cause = 'S' diag_code = 'K35.8' hosp_id = 'H01' admit_date = '20261115' disch_date = '20261118'
    docs = 'XXXX' apply_date = '20261125' )                                      " 生效 15 天就因病住院
  ( claim_id = 'C004' policy_no = 'P202' cause = 'I' diag_code = 'S06.0' hosp_id = 'H01' admit_date = '20261120' disch_date = '20261122'
    docs = 'XXXX' apply_date = '20261205' )                                      " 同一張保單，但是意外受傷
  ( claim_id = 'C005' policy_no = 'P203' cause = 'S' diag_code = 'E11.9' hosp_id = 'H02' admit_date = '20261010' disch_date = '20261013'
    docs = 'XXXX' apply_date = '20261020' )                                      " 保單停效
  ( claim_id = 'C006' policy_no = 'P204' cause = 'S' diag_code = 'O80' hosp_id = 'H03' admit_date = '20261005' disch_date = '20261008'
    excl_code = 'PREG' docs = 'XXXX' apply_date = '20261015' )                   " 一般分娩
  ( claim_id = 'C007' policy_no = 'P204' cause = 'S' diag_code = 'Z00.0' hosp_id = 'H03' admit_date = '20261110' disch_date = '20261111'
    excl_code = 'CHEK' docs = 'XXXX' apply_date = '20261118' )                   " 住院做健康檢查
  ( claim_id = 'C008' policy_no = 'P204' cause = 'S' diag_code = 'I21.9' hosp_id = 'H03' admit_date = '20240301' disch_date = '20240310'
    docs = 'XXXX' apply_date = '20261120' )                                      " 2024 年的住院，超過 2 年才申請
  ( claim_id = 'C009' policy_no = 'P204' cause = 'S' diag_code = 'K80.2' hosp_id = 'H02' admit_date = '20261120' disch_date = '20261124'
    docs = 'XX X' apply_date = '20261201' )                                      " 沒附診斷書
  ( claim_id = 'C010' policy_no = 'P201' cause = 'S' diag_code = 'J18.9' hosp_id = 'H01' admit_date = '20261018' disch_date = '20261112'
    opd_visits = 1 docs = 'XXXX' apply_date = '20261120' )                       " C001 出院 11 天後，同醫院、同疾病再住院
  ( claim_id = 'C011' policy_no = 'P201' cause = 'S' diag_code = 'A09' hosp_id = 'H01' admit_date = '20261201' disch_date = '20261128'
    docs = 'XXXX' apply_date = '20261205' )                                      " 出院日打錯
  ( claim_id = 'C012' policy_no = 'P999' cause = 'S' diag_code = 'J06.9' hosp_id = 'H01' admit_date = '20261101' disch_date = '20261103'
    docs = 'XXXX' apply_date = '20261110' )                                      " 保單號碼不存在
  ( claim_id = 'C013' policy_no = 'P204' cause = 'I' diag_code = 'S82.2' hosp_id = 'H03' admit_date = '20261101' disch_date = '20261103'
    icu_days = 1 opd_visits = 4 docs = 'XXXX' apply_date = '20261201' ) ).       " 跌倒骨折、加護病房 1 天

" ② 建立處理器，依審核順序加入 6 條規則
DATA(lo_processor) = NEW zcl_claim_processor(         " 建立處理器
  it_policies = lt_policies                           " 傳入保單
  io_calc     = NEW zcl_benefit_calc( ) ).            " 傳入給付計算器
lo_processor->add_rule( NEW zcl_rule_data_valid( ) ).     " 1 資料檢核
lo_processor->add_rule( NEW zcl_rule_documents( ) ).      " 2 應備文件（第24條）
lo_processor->add_rule( NEW zcl_rule_policy_active( ) ).  " 3 保單有效
lo_processor->add_rule( NEW zcl_rule_time_limit( ) ).     " 4 請求權時效（第27條）
lo_processor->add_rule( NEW zcl_rule_waiting_period( ) ). " 5 疾病等待期間（第2條）
lo_processor->add_rule( NEW zcl_rule_exclusion( ) ).      " 6 除外責任（第15條）

" ③ 執行審核
DATA(lt_results) = lo_processor->process( lt_claims ).   " 審核全部案件

" ④ 輸出明細
WRITE / `案件  保單  狀態 日數   日額金   加護   門診     合計  給付期限    條款    說明`. " 表頭
LOOP AT lt_results INTO DATA(ls_result).                  " 一筆一筆輸出
  DATA(lv_due) = COND string( WHEN ls_result-due_date IS INITIAL THEN `-         ` " 沒有給付就不顯示期限
                              ELSE |{ ls_result-due_date DATE = ISO }| ).
  WRITE / |{ ls_result-claim_id WIDTH = 5 } { ls_result-policy_no WIDTH = 5 } { ls_result-status WIDTH = 4 }| &&
          |{ ls_result-hosp_days WIDTH = 4 ALIGN = RIGHT } { ls_result-benefit-day_amt WIDTH = 8 ALIGN = RIGHT }| &&
          |{ ls_result-benefit-icu_amt WIDTH = 7 ALIGN = RIGHT }{ ls_result-benefit-opd_amt WIDTH = 7 ALIGN = RIGHT }| &&
          |{ ls_result-benefit-total WIDTH = 9 ALIGN = RIGHT }  { lv_due WIDTH = 10 }  { ls_result-clause WIDTH = 6 }  { ls_result-reason }|.
ENDLOOP.                                                  " 迴圈結束

" ⑤ 統計各狀態件數與金額
DATA: lv_cnt_a TYPE i, lv_cnt_r TYPE i, lv_cnt_p TYPE i, lv_cnt_d TYPE i, " 各狀態件數
      lv_amt_a TYPE i, lv_amt_r TYPE i.                   " 核准、覆核金額
LOOP AT lt_results INTO ls_result.                        " 再跑一次結果
  CASE ls_result-status.                                  " 依狀態分流
    WHEN zif_claim_types=>c_status-approved.              " 核准
      lv_cnt_a = lv_cnt_a + 1.
      lv_amt_a = lv_amt_a + ls_result-benefit-total.
    WHEN zif_claim_types=>c_status-review.                " 人工覆核
      lv_cnt_r = lv_cnt_r + 1.
      lv_amt_r = lv_amt_r + ls_result-benefit-total.
    WHEN zif_claim_types=>c_status-pending.               " 補件
      lv_cnt_p = lv_cnt_p + 1.
    WHEN zif_claim_types=>c_status-rejected.              " 拒絕
      lv_cnt_d = lv_cnt_d + 1.
  ENDCASE.                                                " 分流結束
ENDLOOP.                                                  " 迴圈結束
WRITE / `------------------------------------------------------------`. " 分隔線
WRITE / |核准 { lv_cnt_a } 件，給付合計 { lv_amt_a }|.
WRITE / |覆核 { lv_cnt_r } 件，待核金額 { lv_amt_r }|.
WRITE / |補件 { lv_cnt_p } 件|.
WRITE / |拒絕 { lv_cnt_d } 件|.

" ⑥ 第22條：可歸責於公司而逾期給付時，加計年利一分的遲延利息
READ TABLE lt_results INTO ls_result WITH KEY claim_id = 'C001'. " 拿 C001 當例子
WRITE / |範例：{ ls_result-claim_id } 若逾期 10 日給付，遲延利息 { zcl_benefit_calc=>late_interest( iv_amount = ls_result-benefit-total iv_days_late = 10 ) } 元|.
