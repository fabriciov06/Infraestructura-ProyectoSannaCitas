output "queue_arn" {
  value = aws_sqs_queue.notifications.arn
}

output "queue_url" {
  value = aws_sqs_queue.notifications.id
}

output "sns_topic_arn" {
  value = aws_sns_topic.alerts.arn
}

output "lambda_function_name" {
  value = aws_lambda_function.notifications.function_name
}
