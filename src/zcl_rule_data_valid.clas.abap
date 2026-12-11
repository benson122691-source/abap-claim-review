CLASS zcl_rule_data_valid DEFINITION PUBLIC          " 規則 1：收件資料檢核（日期、日數是否合理）
  CREATE PUBLIC.                                      " 任何人都可以建立
  PUBLIC SECTION.                                     " 公開區
    INTERFACES zif_claim_rule.                        " 實作審核規則介面
ENDCLASS.                                             " 定義結束

CLASS zcl_rule_data_valid IMPLEMENTATION.             " 實作
  METHOD zif_claim_rule~check.                        " 實作 check
    IF is_claim-disch_date < is_claim-admit_date.     " 出院日早於入院日
      RAISE EXCEPTION TYPE zcx_claim_error            " 丟出例外
        EXPORTING iv_reason = `資料錯誤：出院日早於入院日`. " 原因
    ENDIF.                                            " 條件結束
    DATA(lv_days) = is_claim-disch_date - is_claim-admit_date + 1. " 住院日數（含入院、出院當日）
    IF is_claim-icu_days < 0 OR is_claim-icu_days > lv_days " 加護病房日數不能是負的，也不能比住院日數多
    OR is_claim-opd_visits < 0.                       " 門診次數不能是負的
      RAISE EXCEPTION TYPE zcx_claim_error            " 丟出例外
        EXPORTING iv_reason = `資料錯誤：加護病房日數或門診次數不合理`. " 原因
    ENDIF.                                            " 條件結束
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
