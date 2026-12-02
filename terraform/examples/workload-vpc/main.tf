# A NAT-free VPC in one workload account.
#
# Run with management account credentials (or the AdministratorAccess
# permission set): the provider steps into the workload account through
# OrganizationAccountAccessRole, which the guardrails protect.
#
#   terraform init
#   terraform apply -var-file=prod.tfvars
#
# Repeat per account with a different tfvars file and state key.

provider "aws" {
  region = var.region

  assume_role {
    role_arn     = "arn:aws:iam::${var.account_id}:role/OrganizationAccountAccessRole"
    session_name = "startup-aws-baseline"
  }

  # Refuse to run against any other account, whatever credentials are
  # loaded.
  allowed_account_ids = [var.account_id]

  default_tags {
    tags = merge(var.tags, { "managed-by" = "startup-aws-baseline" })
  }
}

module "vpc" {
  source = "../../modules/vpc"

  name                = var.name
  cidr_block          = var.cidr_block
  nat_mode            = var.nat_mode
  interface_endpoints = var.interface_endpoints
  tags                = var.tags
}
