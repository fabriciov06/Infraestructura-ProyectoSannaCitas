
# Monitoreo de errores de ejecucion de Lambda

resource "aws_cloudwatch_metric_alarm" "lambda_errors" {
  alarm_name          = "${var.prefix}-lambda-errors"
  alarm_description   = "Errores de ejecucion en Lambda"
  namespace           = "AWS/Lambda"
  metric_name         = "Errors"
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = aws_lambda_function.notifications.function_name
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
}

# Detectar fallos de notificaciones registrados por Lambda

resource "aws_cloudwatch_log_metric_filter" "notification_failures" {
  name           = "${var.prefix}-notification-failures"
  log_group_name = aws_cloudwatch_log_group.lambda.name
  pattern        = "\"notification_failed\""

  metric_transformation {
    name      = "NotificationFailures"
    namespace = "SannaCitas/${var.prefix}"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "notification_failures" {
  alarm_name          = "${var.prefix}-notification-failures"
  alarm_description   = "Fallo durante el procesamiento de una notificacion"
  namespace           = "SannaCitas/${var.prefix}"
  metric_name         = "NotificationFailures"
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.alerts.arn]

  depends_on = [
    aws_cloudwatch_log_metric_filter.notification_failures
  ]
}
