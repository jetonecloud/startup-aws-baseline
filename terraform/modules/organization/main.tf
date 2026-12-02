# The organization itself. Run this module from the management account
# (the account that pays the bill). Every other account is a member.
#
# If you already have an organization, import it rather than letting
# Terraform try to create a second one, which AWS refuses:
#
#   terraform import 'module.organization.aws_organizations_organization.this' o-xxxxxxxxxx
resource "aws_organizations_organization" "this" {
  feature_set                   = "ALL"
  aws_service_access_principals = sort(var.aws_service_access_principals)
  enabled_policy_types          = sort(var.enabled_policy_types)
}

locals {
  root_id = aws_organizations_organization.this.roots[0].id

  top_level_ous = { for k, ou in var.organizational_units : k => ou if ou.parent == null }
  nested_ous    = { for k, ou in var.organizational_units : k => ou if ou.parent != null }
}

resource "aws_organizations_organizational_unit" "top" {
  for_each = local.top_level_ous

  name      = each.value.name
  parent_id = local.root_id
  tags      = var.tags
}

resource "aws_organizations_organizational_unit" "nested" {
  for_each = local.nested_ous

  name      = each.value.name
  parent_id = aws_organizations_organizational_unit.top[each.value.parent].id
  tags      = var.tags
}

locals {
  ou_ids = merge(
    { for k, ou in aws_organizations_organizational_unit.top : k => ou.id },
    { for k, ou in aws_organizations_organizational_unit.nested : k => ou.id },
  )
}

resource "aws_organizations_account" "this" {
  for_each = var.accounts

  name      = each.value.name
  email     = each.value.email
  parent_id = local.ou_ids[each.value.ou]

  role_name                  = var.account_access_role_name
  iam_user_access_to_billing = each.value.iam_user_access_to_billing ? "ALLOW" : "DENY"

  # Never close an AWS account because a line was deleted from a map.
  # A closed account cannot be reopened after 90 days and its email
  # address can never be reused.
  close_on_deletion = false

  tags = merge(var.tags, each.value.tags)

  lifecycle {
    # Both are only honoured by the CreateAccount call. AWS does not
    # return role_name afterwards, so without this every plan would
    # propose replacing the account.
    ignore_changes = [role_name, iam_user_access_to_billing]

    precondition {
      condition     = contains(keys(var.organizational_units), each.value.ou)
      error_message = "Account '${each.key}' names OU '${each.value.ou}', which is not in organizational_units."
    }
  }
}
