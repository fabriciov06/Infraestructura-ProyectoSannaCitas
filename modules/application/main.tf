
data "aws_partition" "current" {}

locals {
  # DEV puede usar temporalmente el secreto administrado por RDS.
  # PROD exige un secreto distinto con un usuario de aplicacion.
  db_secret = var.app_db_secret_arn != "" ? var.app_db_secret_arn : aws_db_instance.main.master_user_secret[0].secret_arn
  scaling   = var.deploy_app && var.enable_scaling
}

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

# ============================================================
# AMAZON RDS POSTGRESQL
# ============================================================

resource "aws_db_subnet_group" "main" {
  name       = "${var.prefix}-db"
  subnet_ids = var.db_subnet_ids
}

resource "aws_db_instance" "main" {
  identifier                      = "${var.prefix}-postgres"
  engine                          = "postgres"
  engine_version                  = "16"
  instance_class                  = var.db_instance_class
  allocated_storage               = 20
  max_allocated_storage           = 100
  storage_type                    = "gp3"
  storage_encrypted               = true
  db_name                         = "sannacitas"
  username                        = "sannaadmin"
  manage_master_user_password     = true
  port                            = 5432
  db_subnet_group_name            = aws_db_subnet_group.main.name
  vpc_security_group_ids          = [var.db_sg_id]
  publicly_accessible             = false
  multi_az                        = var.db_multi_az
  backup_retention_period         = var.db_backup_days
  deletion_protection             = var.production
  skip_final_snapshot             = !var.production
  final_snapshot_identifier       = var.production ? "${var.prefix}-final" : null
  auto_minor_version_upgrade      = true
  copy_tags_to_snapshot           = true
  enabled_cloudwatch_logs_exports = ["postgresql", "upgrade"]

  # Enhanced Monitoring del sistema operativo.
  monitoring_interval = 60
  monitoring_role_arn = aws_iam_role.rds_monitoring.arn

  # Database Insights y analisis del rendimiento SQL.
  database_insights_mode                = "standard"
  performance_insights_enabled          = true
  performance_insights_retention_period = 7
  performance_insights_kms_key_id       = aws_kms_key.rds_performance.arn

  depends_on = [
    aws_cloudwatch_log_group.rds,
    aws_iam_role_policy_attachment.rds_monitoring
  ]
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
# AMAZON ECS CLUSTER
# ============================================================

resource "aws_ecs_cluster" "main" {
  name = "${var.prefix}-cluster"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  depends_on = [
    aws_cloudwatch_log_group.rendimiento
  ]
}

# ============================================================
# IAM - ROL DE EJECUCION DE ECS
# ============================================================

resource "aws_iam_role" "execution" {
  name = "${var.prefix}-ecs-execution"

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
  name               = "${var.prefix}-ecs-task"
  assume_role_policy = aws_iam_role.execution.assume_role_policy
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

# ============================================================
# ECS FARGATE - DEFINICION DE TAREA
# ============================================================

resource "aws_ecs_task_definition" "app" {
  count                    = var.deploy_app ? 1 : 0
  family                   = "${var.prefix}-api"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = tostring(var.task_cpu)
  memory                   = tostring(var.task_memory)
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.task.arn

  container_definitions = jsonencode([{
    name      = "api"
    image     = "${aws_ecr_repository.app.repository_url}:${var.app_image_tag}"
    essential = true

    portMappings = [{
      containerPort = var.app_port
      protocol      = "tcp"
    }]

    environment = [
      {
        name  = "APP_PORT"
        value = tostring(var.app_port)
      },
      {
        name  = "APP_ENV"
        value = var.production ? "prod" : "dev"
      },
      {
        name  = "DB_HOST"
        value = aws_db_instance.main.address
      },
      {
        name  = "DB_PORT"
        value = "5432"
      },
      {
        name  = "DB_NAME"
        value = aws_db_instance.main.db_name
      },
      {
        name  = "DB_SSLMODE"
        value = "verify-full"
      },
      {
        name  = "DB_POOL_TIMEOUT_MS"
        value = "5000"
      },
      {
        name  = "SQS_QUEUE_URL"
        value = var.queue_url
      },
      {
        name  = "NOTIFICATIONS_ENABLED"
        value = tostring(var.enable_notifications)
      },
      {
        name  = "AWS_REGION"
        value = var.region
      }
    ]

    secrets = [
      {
        name      = "DB_USER"
        valueFrom = "${local.db_secret}:username::"
      },
      {
        name      = "DB_PASSWORD"
        valueFrom = "${local.db_secret}:password::"
      }
    ]

    logConfiguration = {
      logDriver = "awslogs"

      options = {
        awslogs-group         = aws_cloudwatch_log_group.app.name
        awslogs-region        = var.region
        awslogs-stream-prefix = "api"
      }
    }
  }])
}

# ============================================================
# ECS FARGATE - SERVICIO DE APLICACION
# ============================================================

resource "aws_ecs_service" "app" {
  count                              = var.deploy_app ? 1 : 0
  name                               = "${var.prefix}-api"
  cluster                            = aws_ecs_cluster.main.id
  task_definition                    = aws_ecs_task_definition.app[0].arn
  launch_type                        = "FARGATE"
  platform_version                   = "LATEST"
  desired_count                      = var.min_tasks
  availability_zone_rebalancing      = "ENABLED"
  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200
  health_check_grace_period_seconds  = 30
  wait_for_steady_state              = true
  enable_ecs_managed_tags            = true
  propagate_tags                     = "SERVICE"

  tags = {
    Service     = "SannaCitas"
    Environment = var.production ? "Prod" : "Dev"
    Componente  = "API"
  }

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = var.app_subnet_ids
    security_groups  = [var.app_sg_id]
    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = var.target_group_arn
    container_name   = "api"
    container_port   = var.app_port
  }

  lifecycle {
    ignore_changes = [desired_count]
  }

  depends_on = [
    aws_iam_role_policy_attachment.execution,
    aws_iam_role_policy.read_secret,
    aws_iam_role_policy.send_queue
  ]
}

# ============================================================
# AUTO SCALING DE ECS FARGATE
# ============================================================

resource "aws_appautoscaling_target" "app" {
  count              = local.scaling ? 1 : 0
  min_capacity       = var.min_tasks
  max_capacity       = var.max_tasks
  resource_id        = "service/${aws_ecs_cluster.main.name}/${aws_ecs_service.app[0].name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

# Target Tracking con CPU objetivo del 70%.

resource "aws_appautoscaling_policy" "cpu_target" {
  count              = local.scaling ? 1 : 0
  name               = "${var.prefix}-cpu-target"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.app[0].resource_id
  scalable_dimension = aws_appautoscaling_target.app[0].scalable_dimension
  service_namespace  = aws_appautoscaling_target.app[0].service_namespace

  target_tracking_scaling_policy_configuration {
    target_value       = 70
    scale_out_cooldown = 60
    scale_in_cooldown  = 300
    disable_scale_in   = false

    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
  }
}
