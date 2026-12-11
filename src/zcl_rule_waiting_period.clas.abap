CLASS zcl_rule_waiting_period DEFINITION PUBLIC      " 規則 5：疾病等待期間 30 日（第2條）
  CREATE PUBLIC.                                      " 任何人都可以建立
  PUBLIC SECTION.                                     " 公開區
    INTERFACES zif_claim_rule.                        " 實作審核規則介面
ENDCLASS.                                             " 定義結束

CLASS zcl_rule_waiting_period IMPLEMENTATION.         " 實作
  METHOD zif_claim_rule~check.                        " 實作 check
    IF is_claim-cause <> 'S'.                         " 只有「疾病」有等待期間，意外傷害沒有
      RETURN.                                         " 直接通過
    ENDIF.                                            " 條件結束
    DATA lv_first_day TYPE d.                         " 疾病開始可以理賠的第一天（宣告成日期型別）
    lv_first_day = is_policy-eff_date                 " 生效日是第 1 日，
                 + zif_claim_types=>c_1nhi-wait_days. " 加 30 天就是第 31 日：從這天起發生的疾病才算
    IF is_claim-admit_date < lv_first_day.            " 在第 31 日之前就住院
      RAISE EXCEPTION TYPE zcx_claim_error            " 丟出例外
        EXPORTING iv_reason = `疾病等待期間內（生效後 30 日內）` " 原因
                  iv_clause = '第2條'.                " 條款
    ENDIF.                                            " 條件結束
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
