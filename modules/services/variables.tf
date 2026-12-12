variable "prefix" {
  type = string
}

variable "sender_email" {
  type = string
}

variable "operations_email" {
  type = string
}

variable "enable_notifications" {
  type = bool
}

variable "monthly_budget_usd" {
  type = number
}

variable "alb_arn_suffix" {
  type = string
}

variable "target_arn_suffix" {
  type = string
}
variable "logs_kms_key_arn" {
  description = "ARN de la clave KMS para cifrar logs"
  type        = string
}

variable "region" {
  type = string
}
