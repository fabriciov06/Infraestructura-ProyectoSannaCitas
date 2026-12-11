terraform {
  required_version = ">= 1.10, < 2.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.0"
    }
  }
  # Bucket preexistente; clave distinta por entorno, indicada en terraform init.
  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }
}
provider "aws" {
  region = var.aws_region
  default_tags {
    tags = {
      Proyecto        = "SannaCitas"
      Entorno         = var.entorno
      ProyectoEntorno = "sannacitas-${var.entorno}"
      Service         = "SannaCitas"
      Environment     = var.entorno == "prod" ? "Prod" : (var.entorno == "qa" ? "QA" : "Dev")
    }
  }
}
