CLASS zcl_rule_policy_active DEFINITION PUBLIC        " 規則 3：保單是否有效、住院是否在保單期間內
  CREATE PUBLIC.                                      " 任何人都可以建立
  PUBLIC SECTION.                                     " 公開區
    INTERFACES zif_claim_rule.                        " 實作審核規則介面
ENDCLASS.                                             " 定義結束

CLASS zcl_rule_policy_active IMPLEMENTATION.          " 實作
  METHOD zif_claim_rule~check.                        " 實作 check
    IF is_policy-status <> 'A'.                       " 保單不是有效狀態（例如欠繳保費停效）
      RAISE EXCEPTION TYPE zcx_claim_error            " 丟出例外
        EXPORTING iv_reason = `保單停效中`.           " 原因
    ENDIF.                                            " 條件結束
    IF is_claim-admit_date < is_policy-eff_date       " 入院日在生效日之前
    OR is_claim-admit_date > is_policy-valid_to.      " 或在到期日之後
      RAISE EXCEPTION TYPE zcx_claim_error            " 丟出例外
        EXPORTING iv_reason = `入院日不在保單有效期間`. " 原因
    ENDIF.                                            " 條件結束
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
