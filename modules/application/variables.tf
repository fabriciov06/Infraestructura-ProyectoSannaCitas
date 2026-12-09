variable "prefix" {
  type = string
}

variable "region" {
  type = string
}

variable "production" {
  type = bool
}

variable "app_subnet_ids" {
  type = list(string)
}

variable "db_subnet_ids" {
  type = list(string)
}

variable "app_sg_id" {
  type = string
}

variable "db_sg_id" {
  type = string
}

variable "target_group_arn" {
  type = string
}

variable "queue_arn" {
  type = string
}

variable "queue_url" {
  type = string
}

variable "app_port" {
  type = number
}

variable "app_image_tag" {
  type = string
}

variable "deploy_app" {
  type = bool
}

variable "app_db_secret_arn" {
  type = string
}

variable "task_cpu" {
  type = number
}

variable "task_memory" {
  type = number
}

variable "min_tasks" {
  type = number
}

variable "max_tasks" {
  type = number
}

variable "enable_scaling" {
  type = bool
}

variable "db_instance_class" {
  type = string
}

variable "db_multi_az" {
  type = bool
}

variable "db_backup_days" {
  type = number
}

variable "enable_notifications" {
  description = "Habilita las notificaciones de citas"
  type        = bool
  default     = false
}
variable "sns_topic_arn" {
  description = "ARN del tema SNS para alertas operativas"
  type        = string
}
variable "logs_kms_key_arn" {
  description = "ARN de la clave KMS para cifrar logs"
  type        = string
}
