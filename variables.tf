variable "aws_region" {
  type    = string
  default = "us-east-2"
}

variable "entorno" {
  type    = string
  default = "dev"
}

variable "domain_name" {
  type        = string
  default     = ""
  description = "Dominio real del entorno, por ejemplo un subdominio propio."
}

variable "hosted_zone_id" {
  type        = string
  default     = ""
  description = "ID de zona pública Route 53 existente y delegada."
}

variable "app_port" {
  type    = number
  default = 8080
}

variable "app_image_tag" {
  type    = string
  default = "v1"
}

variable "deploy_app" {
  type        = bool
  default     = false
  description = "Activar ECS después de publicar la imagen en ECR."
}

variable "app_db_secret_arn" {
  type        = string
  default     = ""
  description = "ARN de un secreto JSON username/password de un usuario PostgreSQL con permisos limitados."
}

variable "task_cpu" {
  type    = number
  default = 256
}

variable "task_memory" {
  type    = number
  default = 512
}

variable "min_tasks" {
  type    = number
  default = 1
}

variable "max_tasks" {
  type    = number
  default = 1
}

variable "enable_scaling" {
  type    = bool
  default = false
}

variable "db_instance_class" {
  type    = string
  default = "db.t4g.micro"
}

variable "db_multi_az" {
  type    = bool
  default = false
}

variable "db_backup_days" {
  type    = number
  default = 1
}

variable "sender_email" {
  type        = string
  default     = ""
  description = "Identidad SES real, que debe verificarse."
}

variable "operations_email" {
  type        = string
  default     = ""
  description = "Correo de operaciones para SNS y presupuesto."
}

variable "enable_notifications" {
  type        = bool
  default     = false
  description = "Activar consumo SQS una vez verificada la identidad SES."
}

variable "monthly_budget_usd" {
  type        = number
  default     = null
  description = "Monto mensual en USD acordado por el equipo. Null no crea presupuesto."
}
