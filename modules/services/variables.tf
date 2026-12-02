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
