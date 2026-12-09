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
