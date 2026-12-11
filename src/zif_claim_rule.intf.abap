INTERFACE zif_claim_rule PUBLIC.                      " 審核規則介面：每一條規則都要長這樣
  METHODS check                                       " 規定：每條規則都要有 check 方法
    IMPORTING is_claim  TYPE zif_claim_types=>ty_claim  " 輸入：一件理賠申請
              is_policy TYPE zif_claim_types=>ty_policy " 輸入：這件理賠對應的保單
    RAISING   zcx_claim_error.                        " 不通過就丟出例外
ENDINTERFACE.                                         " 介面結束
