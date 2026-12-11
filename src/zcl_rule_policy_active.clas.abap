CLASS zcl_rule_policy_active DEFINITION PUBLIC        " 規則 2：事故日要在保單有效期間內
  CREATE PUBLIC.                                      " 任何人都可以建立
  PUBLIC SECTION.                                     " 公開區
    INTERFACES zif_claim_rule.                        " 實作審核規則介面
ENDCLASS.                                             " 定義結束

CLASS zcl_rule_policy_active IMPLEMENTATION.          " 實作
  METHOD zif_claim_rule~check.                        " 實作 check
    IF is_claim-event_date < is_policy-valid_from     " 如果事故日在生效日之前
    OR is_claim-event_date > is_policy-valid_to.      " 或是在到期日之後
      RAISE EXCEPTION TYPE zcx_claim_error            " 丟出例外
        EXPORTING iv_reason = `事故日不在保單有效期間`. " 附上原因
    ENDIF.                                            " 條件結束
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
