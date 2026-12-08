# 予算アラート（使いすぎ通知）：1か月の予算 $60。使った額が増えてきたらメールで知らせる
#   - 無料クレジットを引く前の金額で数える（クレジットを引くと常に $0 に見えて、通知が来ないため）
#   - 届け先は alert_email（terraform.tfvars に書く。Git に入れない）
#   - 予算アラートは2つまで無料

resource "aws_budgets_budget" "monthly" {
  name         = "${local.name}-monthly"
  budget_type  = "COST"
  limit_amount = "60"
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_types {
    include_credit = false # クレジットを引かない金額で数える
  }

  # 実際に使った額が $30（予算の半分）を超えた
  notification {
    comparison_operator        = "GREATER_THAN"
    notification_type          = "ACTUAL"
    threshold                  = 50
    threshold_type             = "PERCENTAGE"
    subscriber_email_addresses = [var.alert_email]
  }

  # 実際に使った額が $60（予算）を超えた
  notification {
    comparison_operator        = "GREATER_THAN"
    notification_type          = "ACTUAL"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    subscriber_email_addresses = [var.alert_email]
  }

  # このままだと月末までに $60 を超えそう（予測）
  notification {
    comparison_operator        = "GREATER_THAN"
    notification_type          = "FORECASTED"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    subscriber_email_addresses = [var.alert_email]
  }
}
