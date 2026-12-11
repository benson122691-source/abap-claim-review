CLASS zcl_benefit_calc DEFINITION PUBLIC             " 給付計算：依住院日額條款算出各項保險金
  CREATE PUBLIC.                                      " 任何人都可以建立
  PUBLIC SECTION.                                     " 公開區
    METHODS calculate                                 " 計算一件理賠的給付
      IMPORTING is_claim          TYPE zif_claim_types=>ty_claim  " 理賠申請
                is_policy         TYPE zif_claim_types=>ty_policy " 保單
                iv_prior_days     TYPE i DEFAULT 0    " 同一次住院「之前」已經計入的日數（第13條合併時才會 > 0）
      RETURNING VALUE(rs_benefit) TYPE zif_claim_types=>ty_benefit. " 回傳各項保險金
    CLASS-METHODS late_interest                       " 逾期給付的遲延利息（第22條：年利一分）
      IMPORTING iv_amount          TYPE i             " 應給付金額
                iv_days_late       TYPE i             " 逾期天數
      RETURNING VALUE(rv_interest) TYPE i.            " 利息（四捨五入到元）
ENDCLASS.                                             " 定義結束

CLASS zcl_benefit_calc IMPLEMENTATION.                " 實作
  METHOD calculate.                                   " 計算
    DATA(lv_days) = is_claim-disch_date - is_claim-admit_date + 1. " 住院日數，含入院和出院當日

    " 第14條：同一次住院最多算 365 日，前面已經算過的要扣掉
    rs_benefit-counted_days = nmin( val1 = lv_days    " 本次日數
                                    val2 = zif_claim_types=>c_1nhi-max_days - iv_prior_days ). " 剩下可算的日數
    IF rs_benefit-counted_days < 0.                   " 已經算滿了
      rs_benefit-counted_days = 0.                    " 不再給付
    ENDIF.                                            " 條件結束

    " 第10條：同一次住院前 30 日 × 日額；第 31 日起 × 日額 × 2
    DATA(lv_normal) = nmax( val1 = 0                  " 一般給付日數，不能小於 0
                            val2 = nmin( val1 = rs_benefit-counted_days " 本次計入日數
                                         val2 = zif_claim_types=>c_1nhi-double_after - iv_prior_days ) ). " 30 日還剩幾日
    rs_benefit-doubled_days = rs_benefit-counted_days - lv_normal. " 剩下的就是加倍的日數
    rs_benefit-day_amt = lv_normal * is_policy-daily_amt          " 一般日數 × 日額
                       + rs_benefit-doubled_days * is_policy-daily_amt * 2. " 加倍日數 × 日額 × 2

    " 第11條：加護病房、燒燙傷中心另外給付 日數 × 日額 × 2
    rs_benefit-icu_amt = is_claim-icu_days * is_policy-daily_amt * 2.

    " 第12條：住院前後 2 週內門診 次數 × 日額 × 25%
    rs_benefit-opd_amt = is_claim-opd_visits * is_policy-daily_amt * 25 / 100.

    rs_benefit-total = rs_benefit-day_amt + rs_benefit-icu_amt + rs_benefit-opd_amt. " 合計
  ENDMETHOD.                                          " 方法結束

  METHOD late_interest.                               " 遲延利息
    " 年利一分 = 10%：金額 × 10% × 天數 / 365 = 金額 × 天數 / 3650
    " ABAP 的整數除法會四捨五入，剛好等於「算到元」
    rv_interest = iv_amount * iv_days_late / 3650.
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
