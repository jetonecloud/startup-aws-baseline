output "baseline_policy_id" {
  description = "ID of the baseline guardrails SCP."
  value       = aws_organizations_policy.baseline.id
}

output "region_policy_id" {
  description = "ID of the region restriction SCP, or null when it is not attached anywhere."
  value       = one(aws_organizations_policy.regions[*].id)
}

output "deny_all_policy_id" {
  description = "ID of the deny-all SCP for suspended accounts, or null when not used."
  value       = one(aws_organizations_policy.deny_all[*].id)
}

output "baseline_policy_json" {
  description = "The rendered baseline SCP, for review in a pull request before it is attached to every account."
  value       = jsonencode(local.baseline_policy)
}
