# ============================================================
# PROVEEDORES E IDENTIDAD AWS
# ============================================================

terraform {
  required_providers {
    archive = {
      source = "hashicorp/archive"
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}
