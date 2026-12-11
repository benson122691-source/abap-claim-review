CLASS ltcl_processor DEFINITION FOR TESTING           " 處理器的單元測試
  RISK LEVEL HARMLESS DURATION SHORT FINAL.           " 無害、執行快、不可繼承
  PRIVATE SECTION.                                    " 私有區
    DATA mo_cut TYPE REF TO zcl_claim_processor.      " 被測物件（cut = class under test）
    METHODS setup.                                    " 每個測試前執行：準備處理器
    METHODS claim                                     " 小工具：組一件預設的理賠（疾病、文件齊全）
      IMPORTING iv_id           TYPE c DEFAULT 'T001' " 案件編號
                iv_policy       TYPE c DEFAULT 'P101' " 保單
                iv_cause        TYPE c DEFAULT 'S'    " 原因
                iv_diag         TYPE c DEFAULT 'J18.9' " 診斷碼
                iv_hosp         TYPE c DEFAULT 'H01'  " 醫院
                iv_admit        TYPE d                " 入院日
                iv_disch        TYPE d                " 出院日
                iv_icu          TYPE i DEFAULT 0      " 加護病房日數
                iv_opd          TYPE i DEFAULT 0      " 門診次數
                iv_excl         TYPE c DEFAULT space  " 除外代碼
                iv_docs         TYPE c DEFAULT 'XXXX' " 文件
                iv_apply        TYPE d DEFAULT '20261201' " 文件收齊日
      RETURNING VALUE(rs_claim) TYPE zif_claim_types=>ty_claim.
    METHODS run_one                                   " 小工具：審核一件，回傳結果
      IMPORTING is_claim         TYPE zif_claim_types=>ty_claim
      RETURNING VALUE(rs_result) TYPE zif_claim_types=>ty_result.
    METHODS approve_normal FOR TESTING.               " 一般住院：日額 + 門診 25%
    METHODS double_after_30_days FOR TESTING.         " 第10條：第 31 日起日額 2 倍
    METHODS icu_paid_extra FOR TESTING.               " 第11條：加護病房另給 2 倍
    METHODS review_over_limit FOR TESTING.            " 給付超過 10 萬轉人工
    METHODS waiting_period_rejects FOR TESTING.       " 第2條：生效第 30 日因病住院 → 拒絕
    METHODS waiting_day31_passes FOR TESTING.         " 第2條：生效第 31 日 → 可以賠
    METHODS waiting_not_for_injury FOR TESTING.       " 意外傷害沒有等待期間
    METHODS exclusion_rejects FOR TESTING.            " 第15條：除外責任 → 拒絕
    METHODS unknown_exclusion_review FOR TESTING.     " 不認得的除外代碼 → 轉人工
    METHODS missing_docs_pending FOR TESTING.         " 第24條：缺文件 → 補件
    METHODS time_limit_rejects FOR TESTING.           " 第27條：超過 2 年 → 拒絕
    METHODS lapsed_policy_rejects FOR TESTING.        " 保單停效 → 拒絕
    METHODS invalid_dates_rejects FOR TESTING.        " 出院早於入院 → 拒絕
    METHODS unknown_policy_rejects FOR TESTING.       " 查無保單 → 拒絕
    METHODS merge_within_14_days FOR TESTING.         " 第13條：14 日內再住院合併計算
    METHODS no_merge_after_14_days FOR TESTING.       " 第13條：超過 14 日不合併
    METHODS cap_365_days FOR TESTING.                 " 第14條：同一次住院最多 365 日
    METHODS late_interest_10_percent FOR TESTING.     " 第22條：遲延利息年利一分
ENDCLASS.                                             " 定義結束

CLASS ltcl_processor IMPLEMENTATION.                  " 實作
  METHOD setup.                                       " 準備
    DATA(lt_policies) = VALUE zif_claim_types=>tt_policy( " 測試用的 3 張保單
      ( policy_no = 'P101' product = '1NHI' daily_amt = 2000 eff_date = '20250101' valid_to = '20351231' status = 'A' ) " 有效
      ( policy_no = 'P102' product = '1NHI' daily_amt = 2000 eff_date = '20261101' valid_to = '20361031' status = 'A' ) " 剛生效
      ( policy_no = 'P103' product = '1NHI' daily_amt = 2000 eff_date = '20250101' valid_to = '20351231' status = 'L' ) ). " 停效
    mo_cut = NEW #( it_policies = lt_policies io_calc = NEW zcl_benefit_calc( ) ). " 建立處理器
    mo_cut->add_rule( NEW zcl_rule_data_valid( ) ).     " 6 條規則，順序和報表一樣
    mo_cut->add_rule( NEW zcl_rule_documents( ) ).
    mo_cut->add_rule( NEW zcl_rule_policy_active( ) ).
    mo_cut->add_rule( NEW zcl_rule_time_limit( ) ).
    mo_cut->add_rule( NEW zcl_rule_waiting_period( ) ).
    mo_cut->add_rule( NEW zcl_rule_exclusion( ) ).
  ENDMETHOD.                                          " 方法結束

  METHOD claim.                                       " 組一件理賠
    rs_claim = VALUE #( claim_id = iv_id policy_no = iv_policy cause = iv_cause diag_code = iv_diag
                        hosp_id = iv_hosp admit_date = iv_admit disch_date = iv_disch icu_days = iv_icu
                        opd_visits = iv_opd excl_code = iv_excl docs = iv_docs apply_date = iv_apply ).
  ENDMETHOD.                                          " 方法結束

  METHOD run_one.                                     " 審核一件
    DATA(lt_results) = mo_cut->process( VALUE #( ( is_claim ) ) ). " 用一件呼叫 process
    READ TABLE lt_results INTO rs_result INDEX 1.     " 取出結果
  ENDMETHOD.                                          " 方法結束

  METHOD approve_normal.                              " 住院 5 天、門診 2 次
    DATA(ls_r) = run_one( claim( iv_admit = '20261003' iv_disch = '20261007' iv_opd = 2 iv_apply = '20261015' ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-status exp = 'A' ).               " 核准
    cl_abap_unit_assert=>assert_equals( act = ls_r-benefit-day_amt exp = 10000 ).    " 5 × 2000
    cl_abap_unit_assert=>assert_equals( act = ls_r-benefit-opd_amt exp = 1000 ).     " 2 × 2000 × 25%
    cl_abap_unit_assert=>assert_equals( act = ls_r-due_date exp = '20261030' ).      " 收齊日 + 15 日
  ENDMETHOD.

  METHOD double_after_30_days.                        " 住院 40 天
    DATA(ls_r) = run_one( claim( iv_admit = '20260801' iv_disch = '20260909' ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-hosp_days exp = 40 ).             " 含入院、出院當日
    cl_abap_unit_assert=>assert_equals( act = ls_r-benefit-doubled_days exp = 10 ).  " 第 31～40 日加倍
    cl_abap_unit_assert=>assert_equals( act = ls_r-benefit-day_amt exp = 100000 ).   " 30×2000 + 10×4000
  ENDMETHOD.

  METHOD icu_paid_extra.                              " 住院 5 天，其中 2 天加護病房
    DATA(ls_r) = run_one( claim( iv_admit = '20261003' iv_disch = '20261007' iv_icu = 2 ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-benefit-icu_amt exp = 8000 ).     " 2 × 2000 × 2
    cl_abap_unit_assert=>assert_equals( act = ls_r-benefit-total exp = 18000 ).      " 10000 + 8000
  ENDMETHOD.

  METHOD review_over_limit.                           " 住院 40 天 + 加護病房 3 天 = 112000
    DATA(ls_r) = run_one( claim( iv_admit = '20260801' iv_disch = '20260909' iv_icu = 3 ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-status exp = 'R' ).               " 轉人工
  ENDMETHOD.

  METHOD waiting_period_rejects.                      " 11/1 生效，11/30 是第 30 日
    DATA(ls_r) = run_one( claim( iv_policy = 'P102' iv_admit = '20261130' iv_disch = '20261202' iv_apply = '20261205' ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-status exp = 'D' ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-clause exp = '第2條' ).
  ENDMETHOD.

  METHOD waiting_day31_passes.                        " 12/1 是第 31 日
    DATA(ls_r) = run_one( claim( iv_policy = 'P102' iv_admit = '20261201' iv_disch = '20261203' iv_apply = '20261205' ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-status exp = 'A' ).
  ENDMETHOD.

  METHOD waiting_not_for_injury.                      " 生效第 20 日，但是意外受傷
    DATA(ls_r) = run_one( claim( iv_policy = 'P102' iv_cause = 'I' iv_admit = '20261120' iv_disch = '20261122' ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-status exp = 'A' ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-benefit-total exp = 6000 ).       " 3 × 2000
  ENDMETHOD.

  METHOD exclusion_rejects.                           " 美容手術
    DATA(ls_r) = run_one( claim( iv_admit = '20261003' iv_disch = '20261004' iv_excl = 'COSM' ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-status exp = 'D' ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-clause exp = '第15條' ).
  ENDMETHOD.

  METHOD unknown_exclusion_review.                    " 程式不認得的代碼
    DATA(ls_r) = run_one( claim( iv_admit = '20261003' iv_disch = '20261004' iv_excl = 'ZZZZ' ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-status exp = 'R' ).               " 不亂判，交給人
  ENDMETHOD.

  METHOD missing_docs_pending.                        " 缺診斷書
    DATA(ls_r) = run_one( claim( iv_admit = '20261003' iv_disch = '20261004' iv_docs = 'XX X' ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-status exp = 'P' ).               " 補件，不是拒絕
    cl_abap_unit_assert=>assert_equals( act = ls_r-reason exp = `補件：診斷書` ).
  ENDMETHOD.

  METHOD time_limit_rejects.                          " 2025/3/10 出院，期限 2027/3/10
    DATA(ls_late) = run_one( claim( iv_admit = '20250301' iv_disch = '20250310' iv_apply = '20270311' ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_late-status exp = 'D' ).            " 晚一天 → 拒絕
    cl_abap_unit_assert=>assert_equals( act = ls_late-clause exp = '第27條' ).
    DATA(ls_ok) = run_one( claim( iv_admit = '20250301' iv_disch = '20250310' iv_apply = '20270310' ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_ok-status exp = 'A' ).              " 最後一天 → 可以
  ENDMETHOD.

  METHOD lapsed_policy_rejects.                       " 停效保單
    DATA(ls_r) = run_one( claim( iv_policy = 'P103' iv_admit = '20261003' iv_disch = '20261004' ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-reason exp = `保單停效中` ).
  ENDMETHOD.

  METHOD invalid_dates_rejects.                       " 出院日早於入院日
    DATA(ls_r) = run_one( claim( iv_admit = '20261005' iv_disch = '20261003' ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-status exp = 'D' ).
  ENDMETHOD.

  METHOD unknown_policy_rejects.                      " 不存在的保單
    DATA(ls_r) = run_one( claim( iv_policy = 'P999' iv_admit = '20261003' iv_disch = '20261004' ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_r-reason exp = `查無此保單` ).
  ENDMETHOD.

  METHOD merge_within_14_days.                        " 第一次 5 天，隔 11 天再住 26 天 → 合併算第 6～31 日
    DATA(lt_r) = mo_cut->process( VALUE #(
      ( claim( iv_id = 'T002' iv_admit = '20261018' iv_disch = '20261112' ) )      " 故意把第二次放前面，處理器要自己排序
      ( claim( iv_id = 'T001' iv_admit = '20261003' iv_disch = '20261007' ) ) ) ).
    READ TABLE lt_r INTO DATA(ls_r) WITH KEY claim_id = 'T002'.
    cl_abap_unit_assert=>assert_equals( act = ls_r-linked_to exp = 'T001' ).        " 跟 T001 合併
    cl_abap_unit_assert=>assert_equals( act = ls_r-benefit-doubled_days exp = 1 ).  " 第 31 日加倍
    cl_abap_unit_assert=>assert_equals( act = ls_r-benefit-day_amt exp = 54000 ).   " 25×2000 + 1×4000
    cl_abap_unit_assert=>assert_equals( act = ls_r-status exp = 'R' ).              " 合併案件轉人工確認
  ENDMETHOD.

  METHOD no_merge_after_14_days.                      " 出院後第 15 天才再住院
    DATA(lt_r) = mo_cut->process( VALUE #(
      ( claim( iv_id = 'T001' iv_admit = '20261003' iv_disch = '20261007' ) )
      ( claim( iv_id = 'T002' iv_admit = '20261022' iv_disch = '20261023' ) ) ) ).
    READ TABLE lt_r INTO DATA(ls_r) WITH KEY claim_id = 'T002'.
    cl_abap_unit_assert=>assert_initial( ls_r-linked_to ).                          " 不合併
    cl_abap_unit_assert=>assert_equals( act = ls_r-status exp = 'A' ).
  ENDMETHOD.

  METHOD cap_365_days.                                " 之前已算 360 日，這次再住 10 日 → 只算 5 日
    DATA(ls_b) = NEW zcl_benefit_calc( )->calculate(
      is_claim      = claim( iv_admit = '20261001' iv_disch = '20261010' )
      is_policy     = VALUE #( daily_amt = 2000 )
      iv_prior_days = 360 ).
    cl_abap_unit_assert=>assert_equals( act = ls_b-counted_days exp = 5 ).
    cl_abap_unit_assert=>assert_equals( act = ls_b-day_amt exp = 20000 ).          " 5 × 2000 × 2（都在第 31 日以後）
  ENDMETHOD.

  METHOD late_interest_10_percent.                    " 10 萬逾期 30 天
    cl_abap_unit_assert=>assert_equals(
      act = zcl_benefit_calc=>late_interest( iv_amount = 100000 iv_days_late = 30 )
      exp = 822 ).                                    " 100000 × 10% × 30/365 = 821.9 → 822
  ENDMETHOD.
ENDCLASS.                                             " 實作結束
