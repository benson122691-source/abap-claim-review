CLASS zcx_claim_error DEFINITION PUBLIC               " 自訂例外類別：規則檢查不通過時丟出
  INHERITING FROM cx_static_check CREATE PUBLIC.      " 繼承 cx_static_check：呼叫的人一定要處理
  PUBLIC SECTION.                                     " 公開區
    DATA mv_reason TYPE string READ-ONLY.             " 屬性：拒絕原因，外部只能讀
    METHODS constructor                               " 建構子：建立例外物件時執行
      IMPORTING iv_reason TYPE string OPTIONAL.       " 傳入拒絕原因
ENDCLASS.                                             " 定義結束

CLASS zcx_claim_error IMPLEMENTATION.                 " 實作
  METHOD constructor.                                 " 建構子
    super->constructor( ).                            " 先呼叫父類別的建構子（規定）
    mv_reason = iv_reason.                            " 把原因存起來
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
