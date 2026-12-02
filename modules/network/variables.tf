variable "prefix" {
  type = string
}

variable "region" {
  type = string
}

variable "production" {
  type = bool
}

variable "app_port" {
  type = number
}

variable "https" {
  type = bool
}

variable "domain_name" {
  type = string
}

variable "hosted_zone_id" {
  type = string
}
