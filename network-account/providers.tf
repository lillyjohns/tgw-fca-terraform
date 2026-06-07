terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.50.0"
    }
  }
}

# Network Account (TGW Owner)
provider "aws" {
  region = var.aws_region

  assume_role {
    role_arn     = "arn:aws:iam::${var.network_account_id}:role/${var.assume_role_name}"
    session_name = "terraform-network"
  }

  default_tags {
    tags = {
      Project     = "tgw-fca-demo"
      ManagedBy   = "terraform"
      Environment = "network"
    }
  }
}
