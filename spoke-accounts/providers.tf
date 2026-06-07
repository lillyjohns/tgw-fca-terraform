terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.50.0"
    }
  }
}

# Provider for Prod account
provider "aws" {
  alias  = "prod"
  region = var.aws_region

  assume_role {
    role_arn     = "arn:aws:iam::${var.prod_account_id}:role/${var.assume_role_name}"
    session_name = "terraform-prod"
  }

  default_tags {
    tags = {
      Project     = "tgw-fca-demo"
      ManagedBy   = "terraform"
      Environment = "prod"
    }
  }
}

# Provider for Dev account
provider "aws" {
  alias  = "dev"
  region = var.aws_region

  assume_role {
    role_arn     = "arn:aws:iam::${var.dev_account_id}:role/${var.assume_role_name}"
    session_name = "terraform-dev"
  }

  default_tags {
    tags = {
      Project     = "tgw-fca-demo"
      ManagedBy   = "terraform"
      Environment = "dev"
    }
  }
}

# Network account provider (for TGW route table operations)
provider "aws" {
  alias  = "network"
  region = var.aws_region

  assume_role {
    role_arn     = "arn:aws:iam::${var.network_account_id}:role/${var.assume_role_name}"
    session_name = "terraform-network-spoke"
  }

  default_tags {
    tags = {
      Project   = "tgw-fca-demo"
      ManagedBy = "terraform"
    }
  }
}
