CLASS zcx_claim_error DEFINITION PUBLIC               " 自訂例外類別：規則檢查不通過時丟出
  INHERITING FROM cx_static_check CREATE PUBLIC.      " 繼承 cx_static_check：呼叫的人一定要處理
  PUBLIC SECTION.                                     " 公開區
    DATA mv_reason TYPE string READ-ONLY.             " 不通過的原因
    DATA mv_status TYPE c LENGTH 1 READ-ONLY.         " 結果狀態：D=拒絕、P=補件、R=轉人工
    DATA mv_clause TYPE c LENGTH 8 READ-ONLY.         " 依據的條款
    METHODS constructor                               " 建構子
      IMPORTING iv_reason TYPE string OPTIONAL        " 原因
                iv_status TYPE c DEFAULT 'D'          " 狀態，沒給就是拒絕
                iv_clause TYPE c OPTIONAL.            " 條款
ENDCLASS.                                             " 定義結束

CLASS zcx_claim_error IMPLEMENTATION.                 " 實作
  METHOD constructor.                                 " 建構子
    super->constructor( ).                            " 先呼叫父類別的建構子（規定）
    mv_reason = iv_reason.                            " 存原因
    mv_status = iv_status.                            " 存狀態
    mv_clause = iv_clause.                            " 存條款
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
