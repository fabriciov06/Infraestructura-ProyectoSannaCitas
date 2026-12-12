# ============================================================
# NOTIFICACIONES CON LAMBDA Y SES
# ============================================================

resource "aws_ses_email_identity" "sender" {
  count = var.sender_email != "" ? 1 : 0
  email = var.sender_email
}

resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${var.prefix}-notificaciones"
  retention_in_days = 90
  kms_key_id        = var.logs_kms_key_arn
}

resource "aws_iam_role" "lambda" {
  permissions_boundary = var.permissions_boundary_arn
  name                 = "${var.prefix}-lambda-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow", Action = "sts:AssumeRole",
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "lambda" {
  name = "process-notifications"
  role = aws_iam_role.lambda.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat([
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${aws_cloudwatch_log_group.lambda.arn}:*"
      },
      {
        Effect   = "Allow"
        Action   = ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes"]
        Resource = aws_sqs_queue.notifications.arn
      }
      ], var.sender_email != "" ? [{
        Effect   = "Allow"
        Action   = ["ses:SendEmail"]
        Resource = aws_ses_email_identity.sender[0].arn
    }] : [])
  })
}

data "archive_file" "lambda" {
  type                    = "zip"
  source_content          = replace(file("${path.module}/../../lambda/index.js"), "\r\n", "\n")
  source_content_filename = "index.js"
  output_file_mode        = "0644"
  output_path             = "${path.root}/lambda_function.zip"
}

resource "aws_lambda_function" "notifications" {
  function_name    = "${var.prefix}-notificaciones"
  role             = aws_iam_role.lambda.arn
  runtime          = "nodejs22.x"
  architectures    = ["arm64"]
  handler          = "index.handler"
  filename         = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256
  timeout          = 30
  memory_size      = 128

  environment {
    variables = {
      SENDER_EMAIL = var.sender_email != "" ? var.sender_email : "not-configured"
    }
  }

  # Trazabilidad de invocaciones mediante AWS X-Ray.
  tracing_config {
    mode = "Active"
  }

  depends_on = [
    aws_iam_role_policy.lambda,
    aws_cloudwatch_log_group.lambda,
    aws_iam_role_policy.encrypted_logs,
    aws_iam_role_policy_attachment.lambda_xray
  ]
}

resource "aws_lambda_event_source_mapping" "notifications" {
  event_source_arn                   = aws_sqs_queue.notifications.arn
  function_name                      = aws_lambda_function.notifications.arn
  enabled                            = var.enable_notifications
  batch_size                         = 1
  maximum_batching_window_in_seconds = 0
  function_response_types            = ["ReportBatchItemFailures"]
}

# Porcentaje de respuestas 5xx del backend, agregado en ventanas de 5 minutos.
