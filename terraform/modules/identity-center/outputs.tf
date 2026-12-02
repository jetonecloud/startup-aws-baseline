output "instance_arn" {
  description = "ARN of the IAM Identity Center instance."
  value       = local.instance_arn
}

output "identity_store_id" {
  description = "ID of the Identity Center identity store, where users and groups live."
  value       = local.identity_store_id
}

output "permission_set_arns" {
  description = "Map of permission set name to ARN."
  value       = { for k, ps in aws_ssoadmin_permission_set.this : k => ps.arn }
}

output "group_ids" {
  description = "Map of group display name to identity store group ID."
  value       = local.group_ids
}

output "assignments" {
  description = "Every (group, permission set, account) assignment this module manages, as \"group|permission_set|account\" keys."
  value       = keys(local.assignment_map)
}
