CLASS ltcl_processor DEFINITION FOR TESTING           " 處理器的單元測試
  RISK LEVEL HARMLESS DURATION SHORT FINAL.           " 無害、執行快、不可繼承
  PRIVATE SECTION.                                    " 私有區
    DATA mo_cut TYPE REF TO zcl_claim_processor.      " 被測物件（cut = class under test）
    METHODS setup.                                    " 每個測試前執行：準備處理器
    METHODS run_one                                   " 小工具：審核一件，回傳結果
      IMPORTING iv_policy        TYPE c               " 保單號
                iv_date          TYPE d               " 事故日
                iv_amount        TYPE i               " 申請金額
      RETURNING VALUE(rs_result) TYPE zif_claim_types=>ty_result. " 回傳一筆結果
    METHODS approve_normal FOR TESTING.               " 測試：一般案件自動核准
    METHODS review_large_medical FOR TESTING.         " 測試：醫療險大額要覆核
    METHODS review_large_life FOR TESTING.            " 測試：壽險門檻比較高
    METHODS reject_zero_amount FOR TESTING.           " 測試：金額 0 要拒絕
    METHODS reject_inactive_policy FOR TESTING.       " 測試：保單過期要拒絕
    METHODS reject_over_insured FOR TESTING.          " 測試：超過保額要拒絕
    METHODS reject_unknown_policy FOR TESTING.        " 測試：保單不存在要拒絕
    METHODS payout_not_negative FOR TESTING.          " 測試：給付金額不會變負數
ENDCLASS.                                             " 定義結束

CLASS ltcl_processor IMPLEMENTATION.                  " 實作
  METHOD setup.                                       " 準備
    DATA(lt_policies) = VALUE zif_claim_types=>tt_policy( " 測試用的 2 張保單
      ( policy_no = 'P101' product = 'MED'  insured = 100000 deductible = 2000 valid_from = '20250101' valid_to = '20271231' ) " 醫療險
      ( policy_no = 'P100' product = 'LIFE' insured = 300000 deductible = 0    valid_from = '20250101' valid_to = '20271231' ) ). " 壽險
    mo_cut = NEW #( lt_policies ).                    " 建立處理器
    mo_cut->add_rule( NEW zcl_rule_amount_positive( ) ). " 加入規則 1
    mo_cut->add_rule( NEW zcl_rule_policy_active( ) ).   " 加入規則 2
    mo_cut->add_rule( NEW zcl_rule_within_insured( ) ).  " 加入規則 3
  ENDMETHOD.                                          " 方法結束

  METHOD run_one.                                     " 審核一件
    DATA(lt_results) = mo_cut->process( VALUE #(      " 用一件理賠呼叫 process
      ( claim_id = 'T001' policy_no = iv_policy event_date = iv_date amount = iv_amount ) ) ). " 測試案件
    READ TABLE lt_results INTO rs_result INDEX 1.     " 取出唯一的那筆結果
  ENDMETHOD.                                          " 方法結束

  METHOD approve_normal.                              " 醫療險 3 萬
    DATA(ls_result) = run_one( iv_policy = 'P101' iv_date = '20261105' iv_amount = 30000 ). " 審核
    cl_abap_unit_assert=>assert_equals( act = ls_result-status exp = 'A' ).   " 應該核准
    cl_abap_unit_assert=>assert_equals( act = ls_result-payout exp = 28000 ). " 3 萬扣自負額 2 千 = 2.8 萬
  ENDMETHOD.                                          " 方法結束

  METHOD review_large_medical.                        " 醫療險 8 萬
    DATA(ls_result) = run_one( iv_policy = 'P101' iv_date = '20261110' iv_amount = 80000 ). " 審核
    cl_abap_unit_assert=>assert_equals( act = ls_result-status exp = 'R' ).   " 7.8 萬 > 醫療險門檻 5 萬 → 覆核
  ENDMETHOD.                                          " 方法結束

  METHOD review_large_life.                           " 壽險 8 萬
    DATA(ls_result) = run_one( iv_policy = 'P100' iv_date = '20261110' iv_amount = 80000 ). " 審核
    cl_abap_unit_assert=>assert_equals( act = ls_result-status exp = 'A' ).   " 8 萬 < 壽險門檻 10 萬 → 核准
  ENDMETHOD.                                          " 方法結束

  METHOD reject_zero_amount.                          " 金額 0
    DATA(ls_result) = run_one( iv_policy = 'P101' iv_date = '20261105' iv_amount = 0 ). " 審核
    cl_abap_unit_assert=>assert_equals( act = ls_result-status exp = 'D' ).   " 應該拒絕
    cl_abap_unit_assert=>assert_equals( act = ls_result-reason exp = `理賠金額必須大於 0` ). " 原因正確
  ENDMETHOD.                                          " 方法結束

  METHOD reject_inactive_policy.                      " 事故日在保單到期後
    DATA(ls_result) = run_one( iv_policy = 'P101' iv_date = '20280101' iv_amount = 30000 ). " 審核
    cl_abap_unit_assert=>assert_equals( act = ls_result-status exp = 'D' ).   " 應該拒絕
    cl_abap_unit_assert=>assert_equals( act = ls_result-reason exp = `事故日不在保單有效期間` ). " 原因正確
  ENDMETHOD.                                          " 方法結束

  METHOD reject_over_insured.                         " 申請 15 萬，保額只有 10 萬
    DATA(ls_result) = run_one( iv_policy = 'P101' iv_date = '20261105' iv_amount = 150000 ). " 審核
    cl_abap_unit_assert=>assert_equals( act = ls_result-status exp = 'D' ).   " 應該拒絕
    cl_abap_unit_assert=>assert_equals( act = ls_result-reason exp = `申請金額超過保額` ). " 原因正確
  ENDMETHOD.                                          " 方法結束

  METHOD reject_unknown_policy.                       " 不存在的保單
    DATA(ls_result) = run_one( iv_policy = 'P999' iv_date = '20261105' iv_amount = 30000 ). " 審核
    cl_abap_unit_assert=>assert_equals( act = ls_result-status exp = 'D' ).   " 應該拒絕
    cl_abap_unit_assert=>assert_equals( act = ls_result-reason exp = `查無此保單` ). " 原因正確
  ENDMETHOD.                                          " 方法結束

  METHOD payout_not_negative.                         " 申請 1,500，比自負額 2,000 還少
    DATA(ls_result) = run_one( iv_policy = 'P101' iv_date = '20261105' iv_amount = 1500 ). " 審核
    cl_abap_unit_assert=>assert_equals( act = ls_result-payout exp = 0 ).     " 給付 0，不會是負的
  ENDMETHOD.                                          " 方法結束
ENDCLASS.                                             " 實作結束
