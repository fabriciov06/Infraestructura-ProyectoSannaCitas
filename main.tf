locals {
  prefijo    = "sannacitas-${var.entorno}"
  produccion = var.entorno == "prod"
  usar_https = var.domain_name != "" && var.hosted_zone_id != ""
}

# Reglas para impedir configuraciones incompletas o inseguras de producción.
resource "terraform_data" "configuration" {
  lifecycle {
    precondition {
      condition = !var.prod_academico || (
        local.produccion &&
        var.domain_name == "" &&
        var.hosted_zone_id == "" &&
        var.db_instance_class == "db.t4g.micro" &&
        !var.db_multi_az &&
        var.db_backup_days >= 1 &&
        var.min_tasks >= 2 &&
        var.max_tasks >= var.min_tasks &&
        var.enable_scaling &&
        var.permissions_boundary_arn != null
      )
      error_message = "PROD academico requiere configuracion de demostracion y Boundary IAM."
    }
    precondition {
      condition     = contains(["dev", "qa", "prod"], var.entorno)
      error_message = "El entorno debe ser dev, qa o prod."
    }
    precondition {
      condition     = (var.domain_name == "") == (var.hosted_zone_id == "")
      error_message = "Configura domain_name y hosted_zone_id juntos."
    }
    precondition {
      condition     = !local.produccion || var.prod_academico || (local.usar_https && var.db_multi_az && var.db_backup_days >= 7 && var.min_tasks >= 2 && var.max_tasks >= var.min_tasks && var.enable_scaling)
      error_message = "Producción requiere HTTPS, RDS Multi-AZ, backups, al menos dos tareas y autoescalado."
    }
    precondition {
      condition     = !var.enable_notifications || var.sender_email != ""
      error_message = "Configura una identidad SES verificada antes de habilitar notificaciones."
    }
    precondition {
      condition     = !local.produccion || var.prod_academico || !var.deploy_app || (var.app_db_secret_arn != "" && var.operations_email != "" && var.monthly_budget_usd != null && var.enable_notifications)
      error_message = "Antes de activar ECS en producción configura el usuario de BD, alertas, presupuesto y notificaciones."
    }
    precondition {
      condition     = var.monthly_budget_usd == null ? true : var.monthly_budget_usd > 0 && var.operations_email != ""
      error_message = "El presupuesto debe ser positivo y requiere correo de operaciones."
    }
  }
}

module "network" {
  permissions_boundary_arn = contains(["qa", "prod"], var.entorno) ? var.permissions_boundary_arn : null
  source                   = "./modules/network"
  prefix                   = local.prefijo
  region                   = var.aws_region
  production               = local.produccion
  app_port                 = var.app_port
  https                    = local.usar_https
  domain_name              = var.domain_name
  hosted_zone_id           = var.hosted_zone_id
  logs_kms_key_arn         = aws_kms_key.logs.arn
  depends_on               = [terraform_data.configuration]
}

module "services" {
  permissions_boundary_arn = contains(["qa", "prod"], var.entorno) ? var.permissions_boundary_arn : null
  source                   = "./modules/services"
  prefix                   = local.prefijo
  sender_email             = var.sender_email
  operations_email         = var.operations_email
  enable_notifications     = var.enable_notifications
  monthly_budget_usd       = var.monthly_budget_usd
  alb_arn_suffix           = module.network.alb_arn_suffix
  target_arn_suffix        = module.network.target_arn_suffix
  logs_kms_key_arn         = aws_kms_key.logs.arn
  region                   = var.aws_region
}

module "application" {
  permissions_boundary_arn = contains(["qa", "prod"], var.entorno) ? var.permissions_boundary_arn : null
  source                   = "./modules/application"
  prefix                   = local.prefijo
  region                   = var.aws_region
  production               = local.produccion
  app_subnet_ids           = module.network.app_subnet_ids
  db_subnet_ids            = module.network.db_subnet_ids
  app_sg_id                = module.network.app_sg_id
  db_sg_id                 = module.network.db_sg_id
  target_group_arn         = module.network.target_group_arn
  queue_arn                = module.services.queue_arn
  queue_url                = module.services.queue_url
  app_port                 = var.app_port
  app_image_tag            = var.app_image_tag
  deploy_app               = var.deploy_app
  app_db_secret_arn        = var.app_db_secret_arn
  task_cpu                 = var.task_cpu
  task_memory              = var.task_memory
  min_tasks                = var.min_tasks
  max_tasks                = var.max_tasks
  enable_scaling           = var.enable_scaling
  db_instance_class        = var.db_instance_class
  db_multi_az              = var.db_multi_az
  db_backup_days           = var.db_backup_days
  enable_notifications     = var.enable_notifications
  sns_topic_arn            = module.services.sns_topic_arn
  logs_kms_key_arn         = aws_kms_key.logs.arn
}


