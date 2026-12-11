INTERFACE zif_claim_types PUBLIC.                     " 共用型別介面：整個專案的資料格式和條款參數都定義在這裡

  TYPES: BEGIN OF ty_policy,                          " 保單（模擬保單主檔）
           policy_no TYPE c LENGTH 10,                " 保單號碼
           product   TYPE c LENGTH 4,                 " 商品代碼：1NHI = 住院日額健康保險
           daily_amt TYPE i,                          " 單位日額 × 投保單位數 = 每日可領金額
           eff_date  TYPE d,                          " 契約生效日（等待期間從這天起算）
           valid_to  TYPE d,                          " 契約到期日
           status    TYPE c LENGTH 1,                 " 保單狀態：A=有效、L=停效
         END OF ty_policy.                            " 保單結構結束
  TYPES tt_policy TYPE HASHED TABLE OF ty_policy      " 保單內表：每件理賠都要用保單號查一次，用 HASHED
        WITH UNIQUE KEY policy_no.                    " 唯一鍵：保單號碼

  TYPES: BEGIN OF ty_claim,                           " 一件住院理賠申請（模擬理賠收件檔）
           claim_id   TYPE c LENGTH 10,               " 案件編號
           policy_no  TYPE c LENGTH 10,               " 保單號碼
           cause      TYPE c LENGTH 1,                " 住院原因：S=疾病、I=傷害（意外）
           diag_code  TYPE c LENGTH 8,                " 診斷碼（ICD-10），用來判斷是不是「同一疾病」
           hosp_id    TYPE c LENGTH 6,                " 醫院代碼，用來判斷是不是「同一醫院」
           admit_date TYPE d,                         " 入院日
           disch_date TYPE d,                         " 出院日
           icu_days   TYPE i,                         " 加護病房／燒燙傷中心日數
           opd_visits TYPE i,                         " 住院前後 2 週內的門診次數
           excl_code  TYPE c LENGTH 4,                " 除外事由代碼（理賠人員從診斷書判定，空白=無）
           docs       TYPE c LENGTH 4,                " 應備文件，每一位 X=已附：1 申請書 2 保單 3 診斷書 4 身分證明
           apply_date TYPE d,                         " 文件收齊日（給付期限從這天起算）
         END OF ty_claim.                             " 理賠結構結束
  TYPES tt_claim TYPE STANDARD TABLE OF ty_claim      " 理賠內表
        WITH EMPTY KEY.                               " 不需要 key

  TYPES: BEGIN OF ty_benefit,                         " 給付計算結果（各項保險金拆開列）
           counted_days TYPE i,                       " 本次計入給付的住院日數
           doubled_days TYPE i,                       " 其中加倍給付的日數（同一次住院第 31 日起）
           day_amt      TYPE i,                       " 住院日額保險金
           icu_amt      TYPE i,                       " 加護病房暨燒燙傷中心醫療保險金
           opd_amt      TYPE i,                       " 住院前後門診醫療保險金
           total        TYPE i,                       " 合計
         END OF ty_benefit.                           " 給付結構結束

  TYPES: BEGIN OF ty_result,                          " 審核結果
           claim_id  TYPE c LENGTH 10,                " 案件編號
           policy_no TYPE c LENGTH 10,                " 保單號碼
           hosp_days TYPE i,                          " 本次住院日數（含入院、出院當日）
           linked_to TYPE c LENGTH 10,                " 與哪一件合併為同一次住院（空白=沒有合併）
           benefit   TYPE ty_benefit,                 " 各項保險金
           status    TYPE c LENGTH 1,                 " 結果：A=核准、R=人工覆核、P=補件、D=拒絕
           clause    TYPE c LENGTH 8,                 " 依據的條款（例如 第15條）
           reason    TYPE string,                     " 說明
           due_date  TYPE d,                          " 給付期限（文件收齊日 + 15 日）
         END OF ty_result.                            " 結果結構結束
  TYPES tt_result TYPE STANDARD TABLE OF ty_result    " 結果內表
        WITH EMPTY KEY.                               " 不需要 key

  CONSTANTS: BEGIN OF c_status,                       " 審核狀態常數
               approved TYPE c LENGTH 1 VALUE 'A',    " 核准
               review   TYPE c LENGTH 1 VALUE 'R',    " 人工覆核
               pending  TYPE c LENGTH 1 VALUE 'P',    " 補件
               rejected TYPE c LENGTH 1 VALUE 'D',    " 拒絕
             END OF c_status.                         " 常數結構結束

  CONSTANTS: BEGIN OF c_1nhi,                         " 條款參數（南山人壽新日溢幸福住院日額健康保險樣本條款）
               wait_days    TYPE i VALUE 30,          " 第2條：疾病等待期間 30 日
               double_after TYPE i VALUE 30,          " 第10條：同一次住院超過 30 日的部分，日額 2 倍
               merge_days   TYPE i VALUE 14,          " 第13條：出院後 14 日內同醫院、同原因再住院，視為同一次
               max_days     TYPE i VALUE 365,         " 第14條：同一次住院最高以 365 日計算
               pay_days     TYPE i VALUE 15,          " 第22條：文件收齊後 15 日內給付
               claim_years  TYPE i VALUE 2,           " 第27條：請求權 2 年不行使而消滅
             END OF c_1nhi.                           " 參數結構結束

  CONSTANTS c_review_amount TYPE i VALUE 100000.      " 作業規則（自訂）：單件給付超過 10 萬轉人工覆核
ENDINTERFACE.                                         " 介面結束
