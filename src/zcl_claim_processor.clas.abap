CLASS zcl_claim_processor DEFINITION PUBLIC           " 理賠處理器：負責跑規則、算金額、決定結果
  CREATE PUBLIC.                                      " 任何人都可以建立
  PUBLIC SECTION.                                     " 公開區：外部可以呼叫的方法
    METHODS constructor                               " 建構子：建立處理器時要給它保單資料
      IMPORTING it_policies TYPE zif_claim_types=>tt_policy. " 輸入：所有保單
    METHODS add_rule                                  " 加入一條審核規則
      IMPORTING io_rule TYPE REF TO zif_claim_rule.   " 輸入：任何實作了規則介面的物件
    METHODS process                                   " 審核一批理賠案件
      IMPORTING it_claims         TYPE zif_claim_types=>tt_claim   " 輸入：理賠案件
      RETURNING VALUE(rt_results) TYPE zif_claim_types=>tt_result. " 回傳：審核結果
  PRIVATE SECTION.                                    " 私有區：只有自己能用
    DATA mt_policies TYPE zif_claim_types=>tt_policy. " 屬性：保單資料（HASHED 表）
    DATA mt_rules TYPE STANDARD TABLE OF REF TO zif_claim_rule " 屬性：規則清單
         WITH EMPTY KEY.                              " 內表裡放的是「物件參照」
    METHODS review_limit                              " 取得各險種的覆核門檻
      IMPORTING iv_product      TYPE c                " 輸入：險種
      RETURNING VALUE(rv_limit) TYPE i.               " 回傳：門檻金額
    METHODS calc_payout                               " 計算應給付金額
      IMPORTING is_claim         TYPE zif_claim_types=>ty_claim  " 輸入：理賠申請
                is_policy        TYPE zif_claim_types=>ty_policy " 輸入：保單
      RETURNING VALUE(rv_payout) TYPE i.              " 回傳：給付金額
ENDCLASS.                                             " 定義結束

CLASS zcl_claim_processor IMPLEMENTATION.             " 實作
  METHOD constructor.                                 " 建構子
    mt_policies = it_policies.                        " 把傳進來的保單存成屬性
  ENDMETHOD.                                          " 方法結束

  METHOD add_rule.                                    " 加入規則
    APPEND io_rule TO mt_rules.                       " 把規則物件加到規則清單最後面
  ENDMETHOD.                                          " 方法結束

  METHOD process.                                     " 審核一批案件
    LOOP AT it_claims INTO DATA(ls_claim).            " 一件一件處理理賠申請
      DATA(ls_result) = VALUE zif_claim_types=>ty_result( " 先準備一筆空白結果
        claim_id  = ls_claim-claim_id                 " 填入案件編號
        policy_no = ls_claim-policy_no                " 填入保單號碼
        amount    = ls_claim-amount ).                " 填入申請金額

      READ TABLE mt_policies INTO DATA(ls_policy)     " 用保單號碼去找保單
           WITH TABLE KEY policy_no = ls_claim-policy_no. " HASHED 表用唯一鍵查詢，速度很快
      IF sy-subrc <> 0.                               " 如果找不到保單
        ls_result-status = zif_claim_types=>c_status-rejected. " 結果設為拒絕
        ls_result-reason = `查無此保單`.              " 原因
        APPEND ls_result TO rt_results.               " 加到結果清單
        CONTINUE.                                     " 跳過後面的步驟，直接處理下一件
      ENDIF.                                          " 條件結束

      TRY.                                            " 嘗試執行，準備接住規則丟出的例外
          LOOP AT mt_rules INTO DATA(lo_rule).        " 一條一條執行規則
            lo_rule->check(                           " 呼叫規則的 check（多型：每條規則做的事不同）
              is_claim  = ls_claim                    " 傳入理賠申請
              is_policy = ls_policy ).                " 傳入保單
          ENDLOOP.                                    " 所有規則都通過才會往下走

          ls_result-payout = calc_payout(             " 計算應給付金額
            is_claim  = ls_claim                      " 傳入理賠申請
            is_policy = ls_policy ).                  " 傳入保單

          IF ls_result-payout > review_limit( ls_policy-product ). " 給付金額超過該險種的覆核門檻
            ls_result-status = zif_claim_types=>c_status-review.   " 結果：需主管覆核
            ls_result-reason = `大額案件，需主管覆核`.             " 原因
          ELSE.                                       " 沒有超過門檻
            ls_result-status = zif_claim_types=>c_status-approved. " 結果：自動核准
            ls_result-reason = `自動核准`.            " 原因
          ENDIF.                                      " 條件結束

        CATCH zcx_claim_error INTO DATA(lx_error).    " 任何一條規則不通過，就會跳到這裡
          ls_result-status = zif_claim_types=>c_status-rejected. " 結果：拒絕
          ls_result-reason = lx_error->mv_reason.     " 原因：例外裡記錄的拒絕原因
      ENDTRY.                                         " TRY 結束

      APPEND ls_result TO rt_results.                 " 把這件的結果加到結果清單
    ENDLOOP.                                          " 處理下一件
  ENDMETHOD.                                          " 方法結束

  METHOD review_limit.                                " 各險種的覆核門檻
    CASE iv_product.                                  " 依險種分流
      WHEN 'MED'.                                     " 醫療險
        rv_limit = 50000.                             " 超過 5 萬要覆核
      WHEN OTHERS.                                    " 其他險種
        rv_limit = 100000.                            " 超過 10 萬要覆核
    ENDCASE.                                          " 分流結束
  ENDMETHOD.                                          " 方法結束

  METHOD calc_payout.                                 " 計算給付金額
    rv_payout = is_claim-amount - is_policy-deductible. " 申請金額扣掉自負額
    IF rv_payout < 0.                                 " 如果扣完變負數（申請金額比自負額還小）
      rv_payout = 0.                                  " 給付 0 元
    ENDIF.                                            " 條件結束
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
