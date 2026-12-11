CLASS zcl_rule_amount_positive DEFINITION PUBLIC      " 規則 1：理賠金額必須大於 0
  CREATE PUBLIC.                                      " 任何人都可以建立這個物件
  PUBLIC SECTION.                                     " 公開區
    INTERFACES zif_claim_rule.                        " 實作審核規則介面
ENDCLASS.                                             " 定義結束

CLASS zcl_rule_amount_positive IMPLEMENTATION.        " 實作
  METHOD zif_claim_rule~check.                        " 實作介面的 check 方法
    IF is_claim-amount <= 0.                          " 如果申請金額小於等於 0
      RAISE EXCEPTION TYPE zcx_claim_error            " 丟出例外
        EXPORTING iv_reason = `理賠金額必須大於 0`.   " 附上原因
    ENDIF.                                            " 條件結束
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
