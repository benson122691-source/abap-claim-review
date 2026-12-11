CLASS zcl_rule_within_insured DEFINITION PUBLIC       " 規則 3：申請金額不能超過保額
  CREATE PUBLIC.                                      " 任何人都可以建立
  PUBLIC SECTION.                                     " 公開區
    INTERFACES zif_claim_rule.                        " 實作審核規則介面
ENDCLASS.                                             " 定義結束

CLASS zcl_rule_within_insured IMPLEMENTATION.         " 實作
  METHOD zif_claim_rule~check.                        " 實作 check
    IF is_claim-amount > is_policy-insured.           " 如果申請金額大於保額
      RAISE EXCEPTION TYPE zcx_claim_error            " 丟出例外
        EXPORTING iv_reason = `申請金額超過保額`.     " 附上原因
    ENDIF.                                            " 條件結束
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
