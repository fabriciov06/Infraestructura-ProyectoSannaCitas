# Cifrado de registros operativos de SannaCitas

data "aws_caller_identity" "logs_account" {}

data "aws_partition" "logs_partition" {}

locals {
  log_group_names = [
    "/aws/rds/instance/${local.prefijo}-postgres/postgresql",
    "/aws/rds/instance/${local.prefijo}-postgres/upgrade",
    "/ecs/${local.prefijo}",
    "/aws/ecs/containerinsights/${local.prefijo}-cluster/performance",
    "/aws/lambda/${local.prefijo}-notificaciones",
    "aws-waf-logs-${local.prefijo}",
    "/aws/vpc/${local.prefijo}/flow-logs"
  ]
}

resource "aws_kms_key" "logs" {
  description             = "Cifrado de logs de ${local.prefijo}"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AccountAdministration"
        Effect = "Allow"
        Principal = {
          AWS = "arn:${data.aws_partition.logs_partition.partition}:iam::${data.aws_caller_identity.logs_account.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "CloudWatchLogsEncryption"
        Effect = "Allow"
        Principal = {
          Service = "logs.${var.aws_region}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*"
        ]
        Resource = "*"
        Condition = {
          ArnEquals = {
            "kms:EncryptionContext:aws:logs:arn" = [
              for nombre in local.log_group_names :
              "arn:${data.aws_partition.logs_partition.partition}:logs:${var.aws_region}:${data.aws_caller_identity.logs_account.account_id}:log-group:${nombre}"
            ]
          }
        }
      }
    ]
  })

  tags = {
    Name = "${local.prefijo}-logs-key"
  }
}

resource "aws_kms_alias" "logs" {
  name          = "alias/${local.prefijo}-logs"
  target_key_id = aws_kms_key.logs.key_id
}
