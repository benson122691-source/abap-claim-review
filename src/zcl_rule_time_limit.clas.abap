CLASS zcl_rule_time_limit DEFINITION PUBLIC          " 規則 4：請求權時效 2 年（第27條）
  CREATE PUBLIC.                                      " 任何人都可以建立
  PUBLIC SECTION.                                     " 公開區
    INTERFACES zif_claim_rule.                        " 實作審核規則介面
ENDCLASS.                                             " 定義結束

CLASS zcl_rule_time_limit IMPLEMENTATION.             " 實作
  METHOD zif_claim_rule~check.                        " 實作 check
    DATA lv_deadline TYPE d.                          " 最後可申請日
    lv_deadline = is_claim-disch_date.                " 從出院日（可以請求的那天）起算
    lv_deadline+0(4) = is_claim-disch_date+0(4)       " 年份加 2 年（日期是 YYYYMMDD，前 4 碼是年）
                     + zif_claim_types=>c_1nhi-claim_years.
    IF is_claim-apply_date > lv_deadline.             " 申請日超過期限
      RAISE EXCEPTION TYPE zcx_claim_error            " 丟出例外
        EXPORTING iv_reason = |超過請求權時效（期限 { lv_deadline DATE = ISO }）| " 原因，附上期限
                  iv_clause = '第27條'.               " 條款
    ENDIF.                                            " 條件結束
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
