output "organization_id" {
  description = "The organization ID."
  value       = module.organization.organization_id
}

output "account_ids" {
  description = "Account key to account ID. The workload-vpc example needs these."
  value       = module.organization.account_ids
}

output "ou_ids" {
  description = "OU key to OU ID."
  value       = module.organization.ou_ids
}

output "trail_bucket" {
  description = "Where the organization's audit logs are."
  value       = module.org_cloudtrail.bucket_name
}

output "baseline_scp" {
  description = "The rendered baseline SCP, for review."
  value       = module.guardrails.baseline_policy_json
}

output "permission_sets" {
  description = "Permission set name to ARN, once Identity Center is enabled."
  value       = try(module.identity_center[0].permission_set_arns, {})
}
