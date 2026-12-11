# ============================================================
# VPC FLOW LOGS - AUDITORIA DEL TRAFICO DE RED
# ============================================================

data "aws_partition" "flow_logs" {}

resource "aws_cloudwatch_log_group" "vpc_flow" {
  name              = "/aws/vpc/${var.prefix}/flow-logs"
  retention_in_days = 90
  kms_key_id        = var.logs_kms_key_arn

  tags = {
    Componente = "Auditoria"
  }
}

# Rol exclusivo para la entrega de registros de la VPC.

resource "aws_iam_role" "vpc_flow_logs" {
  permissions_boundary = var.permissions_boundary_arn
  name                 = "${var.prefix}-vpc-flow-logs"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"
      Action = "sts:AssumeRole"

      Principal = {
        Service = "vpc-flow-logs.amazonaws.com"
      }

      Condition = {
        StringEquals = {
          "aws:SourceAccount" = data.aws_caller_identity.alb_logs.account_id
        }

        ArnLike = {
          "aws:SourceArn" = "arn:${data.aws_partition.flow_logs.partition}:ec2:${var.region}:${data.aws_caller_identity.alb_logs.account_id}:vpc-flow-log/*"
        }
      }
    }]
  })
}

# Permisos limitados al grupo de registros de la VPC.

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "publish-vpc-flow-logs"
  role = aws_iam_role.vpc_flow_logs.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "PublishFlowLogs"
        Effect = "Allow"

        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ]

        Resource = [
          aws_cloudwatch_log_group.vpc_flow.arn,
          "${aws_cloudwatch_log_group.vpc_flow.arn}:*"
        ]
      },
      {
        Sid      = "DescribeLogGroups"
        Effect   = "Allow"
        Action   = "logs:DescribeLogGroups"
        Resource = "*"
      },
      {
        Sid    = "EncryptFlowLogs"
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
      }
    ]
  })
}

# Registro del trafico de toda la VPC.

resource "aws_flow_log" "main" {
  vpc_id                   = aws_vpc.main.id
  traffic_type             = "ALL"
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.vpc_flow.arn
  iam_role_arn             = aws_iam_role.vpc_flow_logs.arn
  max_aggregation_interval = 600

  depends_on = [
    aws_iam_role_policy.vpc_flow_logs
  ]

  tags = {
    Name       = "${var.prefix}-flow-logs"
    Componente = "Auditoria"
  }
}
