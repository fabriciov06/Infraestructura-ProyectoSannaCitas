# ============================================================
# AMAZON ECR
# ============================================================

resource "aws_ecr_repository" "app" {
  name                 = "${var.prefix}-app"
  image_tag_mutability = "IMMUTABLE"

  # DEV permite eliminar el repositorio junto a las imagenes.
  force_delete = !var.production

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "KMS"
  }
}

resource "aws_ecr_lifecycle_policy" "untagged" {
  repository = aws_ecr_repository.app.name

  # Las versiones etiquetadas se conservan para rollback.
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Eliminar imagenes sin etiqueta despues de 14 dias"

      selection = {
        tagStatus   = "untagged"
        countType   = "sinceImagePushed"
        countUnit   = "days"
        countNumber = 14
      }

      action = {
        type = "expire"
      }
    }]
  })
}
