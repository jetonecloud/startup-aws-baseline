# Adopting an existing organization

If your company already has an AWS Organization, do not let Terraform
create one. Import what exists, then add the guardrails gradually.

## 1. Import the organization and what is already in it

```sh
cd terraform/examples/management-account
terraform init

terraform import 'module.organization.aws_organizations_organization.this' o-xxxxxxxxxx

# For each existing OU you want to keep, with a key matching
# organizational_units:
terraform import 'module.organization.aws_organizations_organizational_unit.top["workloads"]' ou-xxxx-xxxxxxxx

# For each existing account, with a key matching accounts:
terraform import 'module.organization.aws_organizations_account.this["prod"]' 222222222222
```

Run `terraform plan` until it shows no changes you did not intend. An
account whose `name` or `email` differs will be shown as an in-place
update or, for some fields, a replacement: fix the tfvars, never apply a
replacement of an account.

## 2. Check for old trails and IAM users

- List existing trails in every account. A second trail recording
  management events is billed. Keep the org trail, retire the others.
- List IAM users with access keys (`aws iam generate-credential-report`).
  Each needs a replacement (a role for a workload, Identity Center for a
  person) before `deny_iam_user_access_keys` can be turned on.
- Find EC2 launch templates with `http_tokens = optional` before turning
  on `require_imdsv2`.

## 3. Attach the guardrails to Sandbox first

In the example, change `baseline_target_ids` and `region_target_ids` to
the Sandbox OU only. Apply. Use it for a week. Then move them to the
root.

## 4. Enable Identity Center and migrate people

Give everyone their group before removing their IAM user. Keep one
break-glass IAM user in the management account only, with hardware MFA,
its credentials in a safe, and an alarm on its use.
