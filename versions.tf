terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.64"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.4"
    }
  }

  # bucket e key entram no `terraform init` (-backend-config), um state por ambiente.
  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = var.project
      Environment = var.environment
      ManagedBy   = "terraform"
      Repository  = "fiapx-infra-k8s"
    }
  }
}

locals {
  name       = "${var.project}-${var.environment}"
  ssm_prefix = "/${var.project}/${var.environment}"
}

data "aws_caller_identity" "current" {}

# AWS Academy: a conta não deixa criar roles; cluster e nós usam a LabRole existente.
data "aws_iam_role" "lab" {
  name = var.lab_role_name
}
