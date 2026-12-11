CLASS zcl_claim_processor DEFINITION PUBLIC           " 理賠處理器：跑規則、合併住院、算給付、決定結果
  CREATE PUBLIC.                                      " 任何人都可以建立
  PUBLIC SECTION.                                     " 公開區
    METHODS constructor                               " 建構子：給它保單資料和給付計算器
      IMPORTING it_policies TYPE zif_claim_types=>tt_policy   " 所有保單
                io_calc     TYPE REF TO zcl_benefit_calc.     " 給付計算器
    METHODS add_rule                                  " 加入一條審核規則
      IMPORTING io_rule TYPE REF TO zif_claim_rule.   " 任何實作了規則介面的物件
    METHODS process                                   " 審核一批理賠案件
      IMPORTING it_claims         TYPE zif_claim_types=>tt_claim   " 理賠案件
      RETURNING VALUE(rt_results) TYPE zif_claim_types=>tt_result. " 審核結果（依案件編號排序）
  PRIVATE SECTION.                                    " 私有區
    TYPES: BEGIN OF ty_stay,                          " 已給付的住院紀錄（給第13條合併用）
             policy_no  TYPE c LENGTH 10,             " 保單號碼
             diag_code  TYPE c LENGTH 8,              " 診斷碼
             hosp_id    TYPE c LENGTH 6,              " 醫院
             head_claim TYPE c LENGTH 10,             " 這次住院的第一件案件
             disch_date TYPE d,                       " 最近一次出院日
             cum_days   TYPE i,                       " 這次住院累計已給付日數
           END OF ty_stay.                            " 結構結束
    DATA mt_policies TYPE zif_claim_types=>tt_policy. " 保單資料（HASHED 表）
    DATA mo_calc TYPE REF TO zcl_benefit_calc.        " 給付計算器
    DATA mt_rules TYPE STANDARD TABLE OF REF TO zif_claim_rule WITH EMPTY KEY. " 規則清單
    DATA mt_stays TYPE STANDARD TABLE OF ty_stay WITH EMPTY KEY.               " 住院紀錄
ENDCLASS.                                             " 定義結束

CLASS zcl_claim_processor IMPLEMENTATION.             " 實作
  METHOD constructor.                                 " 建構子
    mt_policies = it_policies.                        " 存保單
    mo_calc = io_calc.                                " 存計算器
  ENDMETHOD.                                          " 方法結束

  METHOD add_rule.                                    " 加入規則
    APPEND io_rule TO mt_rules.                       " 放到規則清單最後面
  ENDMETHOD.                                          " 方法結束

  METHOD process.                                     " 審核一批案件
    CLEAR mt_stays.                                   " 每一批重新開始
    DATA(lt_claims) = it_claims.                      " 複製一份來排序，不動到呼叫端的資料
    SORT lt_claims BY policy_no admit_date claim_id.  " 依保單、入院日排序：合併住院要照時間順序判斷

    LOOP AT lt_claims INTO DATA(ls_claim).            " 一件一件處理
      DATA(ls_result) = VALUE zif_claim_types=>ty_result( " 先準備一筆結果
        claim_id  = ls_claim-claim_id                 " 案件編號
        policy_no = ls_claim-policy_no                " 保單號碼
        hosp_days = nmax( val1 = 0                    " 住院日數（資料錯誤時顯示 0）
                          val2 = ls_claim-disch_date - ls_claim-admit_date + 1 ) ).

      READ TABLE mt_policies INTO DATA(ls_policy)     " 用保單號找保單
           WITH TABLE KEY policy_no = ls_claim-policy_no. " HASHED 表唯一鍵查詢
      IF sy-subrc <> 0.                               " 找不到
        ls_result-status = zif_claim_types=>c_status-rejected. " 拒絕
        ls_result-reason = `查無此保單`.              " 原因
        APPEND ls_result TO rt_results.               " 加入結果
        CONTINUE.                                     " 下一件
      ENDIF.                                          " 條件結束

      TRY.                                            " 跑全部審核規則
          LOOP AT mt_rules INTO DATA(lo_rule).        " 一條一條執行
            lo_rule->check( is_claim  = ls_claim      " 多型：處理器只認得介面
                            is_policy = ls_policy ).
          ENDLOOP.                                    " 全部通過才往下
        CATCH zcx_claim_error INTO DATA(lx_error).    " 任何一條不通過
          ls_result-status = lx_error->mv_status.     " 狀態由規則決定（拒絕／補件／轉人工）
          ls_result-clause = lx_error->mv_clause.     " 條款
          ls_result-reason = lx_error->mv_reason.     " 原因
          APPEND ls_result TO rt_results.             " 加入結果
          CONTINUE.                                   " 下一件
      ENDTRY.                                         " TRY 結束

      " 第13條：同保單、同診斷、同醫院，出院後 14 日內再住院 → 視為同一次住院
      DATA lv_prior TYPE i.                           " 同一次住院之前已計入的日數
      DATA lv_stay_idx TYPE i.                        " 找到的住院紀錄在第幾列
      CLEAR: lv_prior, lv_stay_idx.                   " 每件重新開始
      LOOP AT mt_stays INTO DATA(ls_stay)             " 找之前的住院紀錄
           WHERE policy_no = ls_claim-policy_no       " 同一張保單
             AND diag_code = ls_claim-diag_code       " 同一疾病或傷害
             AND hosp_id   = ls_claim-hosp_id.        " 同一家醫院
        DATA(lv_gap) = ls_claim-admit_date - ls_stay-disch_date. " 出院到再入院隔幾天
        IF lv_gap >= 0 AND lv_gap <= zif_claim_types=>c_1nhi-merge_days. " 在 14 日內
          lv_prior = ls_stay-cum_days.                " 接著之前的日數往下算
          lv_stay_idx = sy-tabix.                     " 記住是哪一列
          ls_result-linked_to = ls_stay-head_claim.   " 記錄跟哪一件合併
        ENDIF.                                        " 條件結束
      ENDLOOP.                                        " 迴圈結束

      ls_result-benefit = mo_calc->calculate(         " 計算各項保險金
        is_claim      = ls_claim                      " 理賠申請
        is_policy     = ls_policy                     " 保單
        iv_prior_days = lv_prior ).                   " 合併時之前的日數

      IF ls_result-benefit-total > zif_claim_types=>c_review_amount. " 金額大
        ls_result-status = zif_claim_types=>c_status-review.         " 轉人工覆核
        ls_result-reason = `給付超過 10 萬，轉人工覆核`.
      ELSEIF ls_result-linked_to IS NOT INITIAL.      " 有合併住院
        ls_result-status = zif_claim_types=>c_status-review.         " 轉人工確認是不是同一原因
        ls_result-clause = '第13條'.
        ls_result-reason = |與 { ls_result-linked_to } 合併為同一次住院，需確認|.
      ELSE.                                           " 其他
        ls_result-status = zif_claim_types=>c_status-approved.       " 自動核准
        ls_result-reason = `自動核准`.
      ENDIF.                                          " 條件結束
      ls_result-due_date = ls_claim-apply_date        " 第22條：文件收齊後 15 日內給付
                         + zif_claim_types=>c_1nhi-pay_days.

      IF lv_stay_idx > 0.                             " 合併：更新原本那筆住院紀錄
        READ TABLE mt_stays INTO ls_stay INDEX lv_stay_idx. " 讀出來
        ls_stay-disch_date = ls_claim-disch_date.     " 出院日改成這次的
        ls_stay-cum_days = lv_prior + ls_result-benefit-counted_days. " 累計日數
        MODIFY mt_stays FROM ls_stay INDEX lv_stay_idx. " 寫回去
      ELSE.                                           " 新的一次住院
        APPEND VALUE #( policy_no  = ls_claim-policy_no " 新增一筆紀錄
                        diag_code  = ls_claim-diag_code
                        hosp_id    = ls_claim-hosp_id
                        head_claim = ls_claim-claim_id
                        disch_date = ls_claim-disch_date
                        cum_days   = ls_result-benefit-counted_days ) TO mt_stays.
      ENDIF.                                          " 條件結束

      APPEND ls_result TO rt_results.                 " 加入結果
    ENDLOOP.                                          " 下一件

    SORT rt_results BY claim_id.                      " 回傳前依案件編號排好
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
