# The management account half of the baseline. Read this file top to
# bottom: it is the walkthrough.
#
# Run it with credentials for the management account (the one that pays
# the bill). Apply it in two steps the first time, because the trail's
# bucket lives in an account this configuration creates:
#
#   terraform init
#   terraform apply -target=module.organization   # creates the org and accounts
#   terraform apply                                # everything else
#
# Account creation is asynchronous at AWS's end and can take a few minutes
# per account; the provider waits for it.

provider "aws" {
  region = var.region

  default_tags {
    tags = merge(var.tags, { "managed-by" = "startup-aws-baseline" })
  }
}

# Reaches into the log archive account through the role AWS created in it
# when the account was made.
provider "aws" {
  alias  = "log_archive"
  region = var.region

  assume_role {
    role_arn     = "arn:aws:iam::${module.organization.account_ids["log_archive"]}:role/OrganizationAccountAccessRole"
    session_name = "startup-aws-baseline"
  }

  default_tags {
    tags = merge(var.tags, { "managed-by" = "startup-aws-baseline" })
  }
}

# 1. The organization, the OU tree, and the accounts.
module "organization" {
  source = "../../modules/organization"

  accounts = var.accounts
  tags     = var.tags
}

# 2. Guardrails on every member account, a region fence, and deny-all
#    for retired accounts. Attach to the Sandbox OU first if you are
#    adopting an organization that already has workloads in it.
module "guardrails" {
  source = "../../modules/guardrails"

  baseline_target_ids  = [module.organization.root_id]
  region_target_ids    = [module.organization.root_id]
  allowed_regions      = var.allowed_regions
  suspended_target_ids = [module.organization.ou_ids["suspended"]]

  require_imdsv2            = var.require_imdsv2
  deny_iam_user_access_keys = var.deny_iam_user_access_keys
  tags                      = var.tags
}

# 3. One audit trail for the whole organization, stored where workload
#    accounts cannot touch it.
module "org_cloudtrail" {
  source = "../../modules/org-cloudtrail"
  providers = {
    aws             = aws
    aws.log_archive = aws.log_archive
  }

  organization_id = module.organization.organization_id
  tags            = var.tags
}

# 4. Sign-in: permission sets, groups, and who gets what where.
#    Enable IAM Identity Center in the console first, then set
#    identity_center_enabled = true.
module "identity_center" {
  source = "../../modules/identity-center"
  count  = var.identity_center_enabled ? 1 : 0

  account_ids = module.organization.account_ids
  assignments = var.assignments
  tags        = var.tags
}

check "home_region_is_allowed" {
  assert {
    condition     = contains(var.allowed_regions, var.region)
    error_message = "var.region (${var.region}) is not in allowed_regions: Identity Center and the trail would be fenced out."
  }
}
