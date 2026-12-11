CLASS zcl_rule_exclusion DEFINITION PUBLIC           " 規則 6：除外責任（第15條）
  CREATE PUBLIC.                                      " 任何人都可以建立
  PUBLIC SECTION.                                     " 公開區
    INTERFACES zif_claim_rule.                        " 實作審核規則介面
ENDCLASS.                                             " 定義結束

CLASS zcl_rule_exclusion IMPLEMENTATION.              " 實作
  METHOD zif_claim_rule~check.                        " 實作 check
    DATA lv_text TYPE string.                         " 除外事由說明
    CASE is_claim-excl_code.                          " 依理賠人員判定的除外代碼分流
      WHEN space.                                     " 空白：沒有除外事由
        RETURN.                                       " 通過
      WHEN 'SELF'.                                    " 第一項第1款
        lv_text = `被保險人故意行為（含自殺及自殺未遂）`.
      WHEN 'CRIM'.                                    " 第一項第2款
        lv_text = `被保險人犯罪行為`.
      WHEN 'DRUG'.                                    " 第一項第3款
        lv_text = `非法施用毒品`.
      WHEN 'COSM'.                                    " 第二項第1款
        lv_text = `美容手術、外科整型`.
      WHEN 'BDEF'.                                    " 第二項第2款
        lv_text = `外觀可見之天生畸形`.
      WHEN 'CHEK'.                                    " 第二項第3款
        lv_text = `健康檢查、療養等非以直接診治為目的`.
      WHEN 'PREG'.                                    " 第二項第4款（條款另列有例外，例如子宮外孕）
        lv_text = `懷孕、分娩及其併發症（非條款例外情形）`.
      WHEN 'INFT'.                                    " 第二項第5款
        lv_text = `不孕症、人工受孕或非治療目的之避孕絕育`.
      WHEN OTHERS.                                    " 不認得的代碼：不能自動判斷
        RAISE EXCEPTION TYPE zcx_claim_error          " 丟出例外，交給人工
          EXPORTING iv_reason = |除外代碼 { is_claim-excl_code } 無法判定，轉人工| " 原因
                    iv_status = zif_claim_types=>c_status-review. " 狀態：人工覆核
    ENDCASE.                                          " 分流結束
    RAISE EXCEPTION TYPE zcx_claim_error              " 有除外事由：拒絕
      EXPORTING iv_reason = |除外責任：{ lv_text }|   " 原因
                iv_clause = '第15條'.                 " 條款
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
