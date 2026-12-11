REPORT zclaim_batch.                                  " 理賠批次審核報表：一次審核一批理賠案件

DATA lt_policies TYPE zif_claim_types=>tt_policy.     " 保單內表
DATA lt_claims TYPE zif_claim_types=>tt_claim.        " 理賠內表

" ① 準備資料。實際在 SAP 會用 SELECT 從資料庫撈，這裡用 VALUE 模擬
lt_policies = VALUE #(                                " 5 張保單
  ( policy_no = 'P100' product = 'LIFE' insured = 300000 deductible = 0    valid_from = '20250101' valid_to = '20271231' ) " 壽險
  ( policy_no = 'P101' product = 'MED'  insured = 100000 deductible = 2000 valid_from = '20250101' valid_to = '20271231' ) " 醫療險
  ( policy_no = 'P102' product = 'MED'  insured = 50000  deductible = 1000 valid_from = '20240101' valid_to = '20251231' ) " 醫療險（已到期）
  ( policy_no = 'P103' product = 'LIFE' insured = 500000 deductible = 0    valid_from = '20260101' valid_to = '20301231' ) " 壽險
  ( policy_no = 'P104' product = 'MED'  insured = 200000 deductible = 5000 valid_from = '20260601' valid_to = '20291231' ) ). " 醫療險（6 月才生效）

lt_claims = VALUE #(                                  " 10 件理賠申請
  ( claim_id = 'C001' policy_no = 'P101' event_date = '20261105' amount = 30000  ) " 一般醫療理賠
  ( claim_id = 'C002' policy_no = 'P101' event_date = '20261110' amount = 80000  ) " 醫療大額
  ( claim_id = 'C003' policy_no = 'P100' event_date = '20261001' amount = 120000 ) " 壽險大額
  ( claim_id = 'C004' policy_no = 'P100' event_date = '20260915' amount = 60000  ) " 一般壽險理賠
  ( claim_id = 'C005' policy_no = 'P102' event_date = '20261020' amount = 20000  ) " 保單已到期
  ( claim_id = 'C006' policy_no = 'P103' event_date = '20261201' amount = 0      ) " 金額為 0
  ( claim_id = 'C007' policy_no = 'P101' event_date = '20261115' amount = 150000 ) " 超過保額
  ( claim_id = 'C008' policy_no = 'P999' event_date = '20261101' amount = 10000  ) " 保單不存在
  ( claim_id = 'C009' policy_no = 'P104' event_date = '20260510' amount = 40000  ) " 事故在生效日前
  ( claim_id = 'C010' policy_no = 'P104' event_date = '20261130' amount = 40000  ) ). " 一般醫療理賠

" ② 建立處理器，並加入 3 條審核規則
DATA(lo_processor) = NEW zcl_claim_processor( lt_policies ). " 建立處理器物件，傳入保單
lo_processor->add_rule( NEW zcl_rule_amount_positive( ) ).   " 規則 1：金額要大於 0
lo_processor->add_rule( NEW zcl_rule_policy_active( ) ).     " 規則 2：保單要在有效期間
lo_processor->add_rule( NEW zcl_rule_within_insured( ) ).    " 規則 3：不能超過保額

" ③ 執行審核
DATA(lt_results) = lo_processor->process( lt_claims ).      " 審核全部案件，取得結果
SORT lt_results BY status claim_id.                         " 依狀態、案件編號排序

" ④ 輸出明細
WRITE / `案件   保單   狀態  申請金額  給付金額  說明`.      " 表頭
LOOP AT lt_results INTO DATA(ls_result).                    " 一筆一筆輸出
  WRITE / |{ ls_result-claim_id WIDTH = 6 } { ls_result-policy_no WIDTH = 6 } { ls_result-status WIDTH = 5 } { ls_result-amount WIDTH = 9 ALIGN = RIGHT } { ls_result-payout WIDTH = 9 ALIGN = RIGHT }  { ls_result-reason }|. " 輸出一列（WIDTH 固定寬度、ALIGN 靠右對齊）
ENDLOOP.                                                    " 迴圈結束

" ⑤ 統計各狀態件數與金額
DATA: lv_approved     TYPE i,                               " 核准件數
      lv_review       TYPE i,                               " 覆核件數
      lv_rejected     TYPE i,                               " 拒絕件數
      lv_payout_ok    TYPE i,                               " 已核准的給付總額
      lv_payout_check TYPE i.                               " 待覆核的給付總額
LOOP AT lt_results INTO ls_result.                          " 再跑一次結果
  CASE ls_result-status.                                    " 依狀態分流
    WHEN zif_claim_types=>c_status-approved.                " 核准
      lv_approved = lv_approved + 1.                        " 件數加 1
      lv_payout_ok = lv_payout_ok + ls_result-payout.       " 累加給付金額
    WHEN zif_claim_types=>c_status-review.                  " 需覆核
      lv_review = lv_review + 1.                            " 件數加 1
      lv_payout_check = lv_payout_check + ls_result-payout. " 累加待覆核金額
    WHEN zif_claim_types=>c_status-rejected.                " 拒絕
      lv_rejected = lv_rejected + 1.                        " 件數加 1
  ENDCASE.                                                  " 分流結束
ENDLOOP.                                                    " 迴圈結束
WRITE / `----------------------------------------`.         " 分隔線
WRITE / |核准 { lv_approved } 件，給付合計 { lv_payout_ok }|.         " 輸出核准統計
WRITE / |覆核 { lv_review } 件，待核金額 { lv_payout_check }|.        " 輸出覆核統計
WRITE / |拒絕 { lv_rejected } 件|.                                    " 輸出拒絕統計
