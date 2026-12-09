# Permitir al rol de ejecucion de ECS escribir logs cifrados

resource "aws_iam_role_policy" "encrypted_logs" {
  name = "encrypted-cloudwatch-logs"
  role = aws_iam_role.execution.id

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
