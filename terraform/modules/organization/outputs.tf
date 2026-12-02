output "organization_id" {
  description = "The organization ID (o-xxxxxxxxxx). Used in the CloudTrail bucket policy and aws:PrincipalOrgID conditions."
  value       = aws_organizations_organization.this.id
}

output "organization_arn" {
  description = "The organization ARN."
  value       = aws_organizations_organization.this.arn
}

output "management_account_id" {
  description = "Account ID of the management account (the one running this module)."
  value       = aws_organizations_organization.this.master_account_id
}

output "root_id" {
  description = "ID of the organization root (r-xxxx). SCPs attached here apply to every member account, never to the management account."
  value       = local.root_id
}

output "ou_ids" {
  description = "Map of OU key (from organizational_units) to OU ID."
  value       = local.ou_ids
}

output "account_ids" {
  description = "Map of account key (from accounts) to account ID. Pass this to identity-center as account_ids."
  value       = { for k, a in aws_organizations_account.this : k => a.id }
}
