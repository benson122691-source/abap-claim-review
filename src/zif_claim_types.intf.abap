INTERFACE zif_claim_types PUBLIC.                     " 共用型別介面：整個專案的資料格式都定義在這裡

  TYPES: BEGIN OF ty_policy,                          " 一張保單長什麼樣（模擬資料庫的保單表）
           policy_no  TYPE c LENGTH 10,               " 保單號碼
           product    TYPE c LENGTH 4,                " 險種：MED=醫療險、LIFE=壽險
           insured    TYPE i,                         " 保額：最多可以賠多少
           deductible TYPE i,                         " 自負額：每次理賠要先扣掉的金額
           valid_from TYPE d,                         " 保單生效日（格式 YYYYMMDD）
           valid_to   TYPE d,                         " 保單到期日
         END OF ty_policy.                            " 保單結構結束
  TYPES tt_policy TYPE HASHED TABLE OF ty_policy      " 保單內表：用 HASHED，因為每件理賠都要用保單號查一次
        WITH UNIQUE KEY policy_no.                    " 唯一鍵：保單號碼

  TYPES: BEGIN OF ty_claim,                           " 一件理賠申請長什麼樣（模擬資料庫的理賠表）
           claim_id   TYPE c LENGTH 10,               " 案件編號
           policy_no  TYPE c LENGTH 10,               " 申請理賠的保單號碼
           event_date TYPE d,                         " 事故發生日
           amount     TYPE i,                         " 申請理賠金額
         END OF ty_claim.                             " 理賠結構結束
  TYPES tt_claim TYPE STANDARD TABLE OF ty_claim      " 理賠內表：照申請順序處理，用 STANDARD 就好
        WITH EMPTY KEY.                               " 不需要 key

  TYPES: BEGIN OF ty_result,                          " 審核結果長什麼樣
           claim_id  TYPE c LENGTH 10,                " 案件編號
           policy_no TYPE c LENGTH 10,                " 保單號碼
           amount    TYPE i,                          " 申請金額
           payout    TYPE i,                          " 應給付金額（扣掉自負額後）
           status    TYPE c LENGTH 1,                 " 結果：A=核准、R=主管覆核、D=拒絕
           reason    TYPE string,                     " 說明原因
         END OF ty_result.                            " 結果結構結束
  TYPES tt_result TYPE STANDARD TABLE OF ty_result    " 結果內表
        WITH EMPTY KEY.                               " 不需要 key

  CONSTANTS: BEGIN OF c_status,                       " 狀態常數：避免在程式裡到處寫死 'A'、'R'、'D'
               approved TYPE c LENGTH 1 VALUE 'A',    " 核准
               review   TYPE c LENGTH 1 VALUE 'R',    " 需主管覆核
               rejected TYPE c LENGTH 1 VALUE 'D',    " 拒絕
             END OF c_status.                         " 常數結構結束
ENDINTERFACE.                                         " 介面結束
