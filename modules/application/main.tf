data "aws_partition" "current" {}

locals {
  # DEV puede usar temporalmente el secreto administrado por RDS.
  # PROD exige un secreto distinto con un usuario de aplicacion.
  db_secret = var.app_db_secret_arn != "" ? var.app_db_secret_arn : aws_db_instance.main.master_user_secret[0].secret_arn
  scaling   = var.deploy_app && var.enable_scaling
}

# ============================================================
# CLOUDWATCH LOGS Y CIFRADO KMS
# ============================================================

resource "aws_cloudwatch_log_group" "rds" {
  for_each          = toset(["postgresql", "upgrade"])
  name              = "/aws/rds/instance/${var.prefix}-postgres/${each.value}"
  retention_in_days = 90
  kms_key_id        = var.logs_kms_key_arn
}

resource "aws_cloudwatch_log_group" "app" {
  name              = "/ecs/${var.prefix}"
  retention_in_days = 90
  kms_key_id        = var.logs_kms_key_arn
}

resource "aws_cloudwatch_log_group" "rendimiento" {
  name              = "/aws/ecs/containerinsights/${var.prefix}-cluster/performance"
  retention_in_days = 90
  kms_key_id        = var.logs_kms_key_arn
}

# ============================================================
# IAM - ROL DE EJECUCION DE ECS
# ============================================================

resource "aws_iam_role" "execution" {
  permissions_boundary = var.permissions_boundary_arn
  name                 = "${var.prefix}-ecs-execution"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = "sts:AssumeRole"

      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "execution" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "read_secret" {
  role = aws_iam_role.execution.id
  name = "read-db-secret"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "secretsmanager:GetSecretValue"
      Resource = local.db_secret
    }]
  })
}

# ============================================================
# IAM - ROL DE LA TAREA ECS
# ============================================================

resource "aws_iam_role" "task" {
  permissions_boundary = var.permissions_boundary_arn
  name                 = "${var.prefix}-ecs-task"
  assume_role_policy   = aws_iam_role.execution.assume_role_policy
}

resource "aws_iam_role_policy" "send_queue" {
  name = "send-notifications"
  role = aws_iam_role.task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "sqs:SendMessage"
      Resource = var.queue_arn
    }]
  })
}
