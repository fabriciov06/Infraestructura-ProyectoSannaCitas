# Clave KMS para cifrar las alertas operativas

resource "aws_kms_key" "alerts" {
  description             = "Cifrado de alertas SNS de ${var.prefix}"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AccountAdministration"
        Effect = "Allow"
        Principal = {
          AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "CloudWatchEncryption"
        Effect = "Allow"
        Principal = {
          Service = "cloudwatch.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey*"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })

  tags = {
    Name = "${var.prefix}-alerts-key"
  }
}

resource "aws_kms_alias" "alerts" {
  name          = "alias/${var.prefix}-alerts"
  target_key_id = aws_kms_key.alerts.key_id
}

# Permitir a Lambda escribir logs cifrados

resource "aws_iam_role_policy" "encrypted_logs" {
  name = "encrypted-cloudwatch-logs"
  role = aws_iam_role.lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "kms:Encrypt",
        "kms:Decrypt",
        "kms:ReEncrypt*",
        "kms:GenerateDataKey*",
        "kms:Describe*"
      ]
      Resource = var.logs_kms_key_arn
      Condition = {
        StringEquals = {
          "kms:ViaService" = "logs.${var.region}.amazonaws.com"
        }
      }
    }]
  })
}
# ============================================================
# AWS X-RAY - TRAZABILIDAD DE LAMBDA
# ============================================================

resource "aws_iam_role_policy_attachment" "lambda_xray" {
  role = aws_iam_role.lambda.name

  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AWSXRayDaemonWriteAccess"
}