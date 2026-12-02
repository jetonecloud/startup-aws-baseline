terraform {
  required_version = ">= 1.7.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0, < 7.0.0"
    }
  }

  # One state per workload account. Same bucket as the management
  # account, different key.
  #
  # backend "s3" {
  #   bucket       = "acme-terraform-state-111111111111"
  #   key          = "baseline/prod-vpc.tfstate"
  #   region       = "us-east-1"
  #   encrypt      = true
  #   use_lockfile = true
  # }
}
