CLASS zcl_rule_documents DEFINITION PUBLIC           " 規則 2：應備文件是否齊全（第24條）
  CREATE PUBLIC.                                      " 任何人都可以建立
  PUBLIC SECTION.                                     " 公開區
    INTERFACES zif_claim_rule.                        " 實作審核規則介面
ENDCLASS.                                             " 定義結束

CLASS zcl_rule_documents IMPLEMENTATION.              " 實作
  METHOD zif_claim_rule~check.                        " 實作 check
    DATA lv_missing TYPE string.                      " 缺少的文件清單
    IF is_claim-docs+0(1) <> 'X'.                     " 第 1 位：保險金申請書
      lv_missing = lv_missing && `申請書 `.           " 記下來
    ENDIF.                                            " 條件結束
    IF is_claim-docs+1(1) <> 'X'.                     " 第 2 位：保險單或其謄本
      lv_missing = lv_missing && `保單 `.             " 記下來
    ENDIF.                                            " 條件結束
    IF is_claim-docs+2(1) <> 'X'.                     " 第 3 位：醫療診斷書或住院證明
      lv_missing = lv_missing && `診斷書 `.           " 記下來
    ENDIF.                                            " 條件結束
    IF is_claim-docs+3(1) <> 'X'.                     " 第 4 位：受益人身分證明
      lv_missing = lv_missing && `身分證明 `.         " 記下來
    ENDIF.                                            " 條件結束
    IF lv_missing IS NOT INITIAL.                     " 有缺文件
      RAISE EXCEPTION TYPE zcx_claim_error            " 丟出例外，但狀態是「補件」不是拒絕
        EXPORTING iv_reason = |補件：{ condense( lv_missing ) }| " 原因：缺哪些文件
                  iv_status = zif_claim_types=>c_status-pending  " 狀態：補件
                  iv_clause = '第24條'.               " 條款
    ENDIF.                                            " 條件結束
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
