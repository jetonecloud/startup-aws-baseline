# IAM Identity Center: one sign-in for every account, short-lived
# credentials, no IAM users.
#
# Identity Center must be enabled once, by hand, in the management account
# before this module runs: AWS has no API to enable an organization
# instance. Console -> IAM Identity Center -> Enable. Pick the region
# carefully; it cannot be moved without deleting the instance.

data "aws_ssoadmin_instances" "this" {}

locals {
  instance_arn      = one(data.aws_ssoadmin_instances.this.arns)
  identity_store_id = one(data.aws_ssoadmin_instances.this.identity_store_ids)

  managed_attachments = merge([
    for ps_name, ps in var.permission_sets : {
      for arn in ps.managed_policy_arns : "${ps_name}|${arn}" => { permission_set = ps_name, arn = arn }
    }
  ]...)

  # One entry per (group, permission set, account). Keys use names only, so
  # they are known at plan time even when the accounts are being created in
  # the same run.
  assignment_map = merge([
    for a in var.assignments : {
      for acct in a.accounts : "${a.group}|${a.permission_set}|${acct}" => {
        group          = a.group
        permission_set = a.permission_set
        account        = acct
      }
    }
  ]...)
}

resource "aws_ssoadmin_permission_set" "this" {
  for_each = var.permission_sets

  name             = each.key
  description      = each.value.description
  instance_arn     = local.instance_arn
  session_duration = each.value.session_duration
  tags             = var.tags
}

resource "aws_ssoadmin_managed_policy_attachment" "this" {
  for_each = local.managed_attachments

  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.value.permission_set].arn
  managed_policy_arn = each.value.arn
}

resource "aws_ssoadmin_permission_set_inline_policy" "this" {
  for_each = { for k, ps in var.permission_sets : k => ps if ps.inline_policy != null }

  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.key].arn
  inline_policy      = each.value.inline_policy
}

resource "aws_identitystore_group" "this" {
  for_each = { for k, g in var.groups : k => g if !g.existing }

  identity_store_id = local.identity_store_id
  display_name      = each.key
  description       = each.value.description # null when unset: AWS rejects ""
}

data "aws_identitystore_group" "existing" {
  for_each = { for k, g in var.groups : k => g if g.existing }

  identity_store_id = local.identity_store_id

  alternate_identifier {
    unique_attribute {
      attribute_path  = "DisplayName"
      attribute_value = each.key
    }
  }
}

locals {
  group_ids = merge(
    { for k, g in aws_identitystore_group.this : k => g.group_id },
    { for k, g in data.aws_identitystore_group.existing : k => g.group_id },
  )
}

resource "aws_ssoadmin_account_assignment" "this" {
  for_each = local.assignment_map

  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.value.permission_set].arn

  principal_type = "GROUP"
  principal_id   = local.group_ids[each.value.group]

  target_type = "AWS_ACCOUNT"
  target_id   = var.account_ids[each.value.account]

  # Managed policies must be attached before the permission set is
  # provisioned into an account, or the first sign-in gets an empty role.
  depends_on = [
    aws_ssoadmin_managed_policy_attachment.this,
    aws_ssoadmin_permission_set_inline_policy.this,
  ]

  lifecycle {
    precondition {
      condition     = contains(keys(var.groups), each.value.group)
      error_message = "Assignment names group '${each.value.group}', which is not in var.groups."
    }
    precondition {
      condition     = contains(keys(var.permission_sets), each.value.permission_set)
      error_message = "Assignment names permission set '${each.value.permission_set}', which is not in var.permission_sets."
    }
    precondition {
      condition     = contains(keys(var.account_ids), each.value.account)
      error_message = "Assignment names account '${each.value.account}', which is not in var.account_ids."
    }
  }
}
