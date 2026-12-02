terraform {
  required_version = ">= 1.7.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0, < 7.0.0"
    }
  }

  # Keep state in S3, in the management account, with native S3 locking
  # (Terraform 1.10+ / OpenTofu 1.10+). Create the bucket by hand first:
  # versioned, encrypted, public access blocked. This state can create and
  # close AWS accounts, so treat read access to it as admin access.
  #
  # backend "s3" {
  #   bucket       = "acme-terraform-state-111111111111"
  #   key          = "baseline/management-account.tfstate"
  #   region       = "us-east-1"
  #   encrypt      = true
  #   use_lockfile = true
  # }
}
