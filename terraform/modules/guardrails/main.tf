resource "aws_organizations_policy" "baseline" {
  name        = "${var.name_prefix}-guardrails"
  description = "Deny leaving the org, root user use, and turning off audit and security services."
  type        = "SERVICE_CONTROL_POLICY"
  content     = jsonencode(local.baseline_policy)
  tags        = var.tags
}

resource "aws_organizations_policy_attachment" "baseline" {
  for_each = toset(var.baseline_target_ids)

  policy_id = aws_organizations_policy.baseline.id
  target_id = each.value
}

resource "aws_organizations_policy" "regions" {
  count = length(var.region_target_ids) > 0 ? 1 : 0

  name        = "${var.name_prefix}-allowed-regions"
  description = "Deny regional actions outside: ${join(", ", var.allowed_regions)}."
  type        = "SERVICE_CONTROL_POLICY"
  content     = jsonencode(local.region_policy)
  tags        = var.tags

  lifecycle {
    precondition {
      condition     = length(var.allowed_regions) > 0
      error_message = "region_target_ids is set but allowed_regions is empty: that would deny every regional action."
    }
  }
}

resource "aws_organizations_policy_attachment" "regions" {
  for_each = toset(var.region_target_ids)

  policy_id = aws_organizations_policy.regions[0].id
  target_id = each.value
}

resource "aws_organizations_policy" "deny_all" {
  count = length(var.suspended_target_ids) > 0 ? 1 : 0

  name        = "${var.name_prefix}-deny-all"
  description = "Suspended accounts: nothing runs, nothing changes."
  type        = "SERVICE_CONTROL_POLICY"
  content     = jsonencode(local.deny_all_policy)
  tags        = var.tags
}

resource "aws_organizations_policy_attachment" "deny_all" {
  for_each = toset(var.suspended_target_ids)

  policy_id = aws_organizations_policy.deny_all[0].id
  target_id = each.value
}
