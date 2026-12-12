# ============================================================
# RDS ENHANCED MONITORING
# ============================================================

data "aws_caller_identity" "rds_monitoring" {}

resource "aws_iam_role" "rds_monitoring" {
  permissions_boundary = var.permissions_boundary_arn
  name                 = "${var.prefix}-rds-monitoring"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"
      Action = "sts:AssumeRole"

      Principal = {
        Service = "monitoring.rds.amazonaws.com"
      }

      Condition = {
        StringEquals = {
          "aws:SourceAccount" = data.aws_caller_identity.rds_monitoring.account_id
        }

        ArnEquals = {
          "aws:SourceArn" = "arn:${data.aws_partition.current.partition}:rds:${var.region}:${data.aws_caller_identity.rds_monitoring.account_id}:db:${var.prefix}-postgres"
        }
      }
    }]
  })

  tags = {
    Componente = "Monitoreo"
  }
}

resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  role = aws_iam_role.rds_monitoring.name

  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# ============================================================
# CIFRADO DE PERFORMANCE INSIGHTS
# ============================================================

resource "aws_kms_key" "rds_performance" {
  description             = "Cifrado de metricas de RDS de ${var.prefix}"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Sid    = "EnableIAMPermissions"
      Effect = "Allow"

      Principal = {
        AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.rds_monitoring.account_id}:root"
      }

      Action   = "kms:*"
      Resource = "*"
    }]
  })

  tags = {
    Name       = "${var.prefix}-rds-performance-key"
    Componente = "Monitoreo"
  }
}

resource "aws_kms_alias" "rds_performance" {
  name          = "alias/${var.prefix}-rds-performance"
  target_key_id = aws_kms_key.rds_performance.key_id
}
