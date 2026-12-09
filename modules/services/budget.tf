# ============================================================
# CONTROL PRESUPUESTARIO
# ============================================================

resource "aws_budgets_budget" "monthly" {
  count        = var.monthly_budget_usd != null ? 1 : 0
  name         = "${var.prefix}-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"
  cost_filter {
    name   = "TagKeyValue"
    values = [format("user:ProyectoEntorno$%s", var.prefix)]
  }
  dynamic "notification" {
    for_each = toset(["80", "100"])
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = tonumber(notification.value)
      threshold_type             = "PERCENTAGE"
      notification_type          = "ACTUAL"
      subscriber_email_addresses = [var.operations_email]
    }
  }
}
