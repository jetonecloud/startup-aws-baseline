# guardrails

Service control policies (SCPs) that stop the expensive mistakes and the
first moves of an attacker, in every member account at once:

| Guardrail | Default | What it stops |
|---|---|---|
| `DenyLeaveOrganization` | on | An account walking out from under every guardrail |
| `DenyRootUser` | on | Any use of a member account's root user |
| `ProtectCloudTrail` | on | Stopping, deleting or narrowing a trail |
| `ProtectSecurityServices` | on | Turning off GuardDuty, Config, Security Hub, Access Analyzer |
| `ProtectAccountSafetySettings` | on | Disabling default EBS encryption or the account S3 public access block |
| `ProtectOrganizationAccessRole` | on | Locking the management account out of a member account |
| Region restriction | when `region_target_ids` set | Regional resources outside `allowed_regions` |
| Deny all | when `suspended_target_ids` set | Anything at all, in retired accounts |
| `DenyIamUsersAndAccessKeys` | **off** | Long-lived credentials |
| `RequireImdsV2` | **off** | EC2 instances that accept IMDSv1 |

```hcl
module "guardrails" {
  source = "../../modules/guardrails"

  baseline_target_ids  = [module.organization.root_id]
  region_target_ids    = [module.organization.root_id]
  allowed_regions      = ["us-east-1", "eu-west-1"]
  suspended_target_ids = [module.organization.ou_ids["suspended"]]

  require_imdsv2 = true
}
```

## Things to know

- **SCPs never apply to the management account.** That is AWS behaviour,
  not a gap in this module. It is why nothing else should run there.
- **The two off-by-default guardrails are off for compatibility, not
  because they are weak.** A new organization should turn both on.
- **The exemption list is a way around the guardrails.** By default it
  holds `OrganizationAccountAccessRole` and the Identity Center
  `AdministratorAccess` role, so the baseline can still be changed. The
  root-user deny has no exemption at all.
- **Include your Identity Center region in `allowed_regions`.**
- **Test in Sandbox first.** Attach to the Sandbox OU, live with it for a
  week, then move the attachment to the root.
- `baseline_policy_json` is an output so the full rendered policy can be
  reviewed in a pull request before it reaches every account.

<!-- BEGIN_TF_DOCS -->
## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| baseline\_target\_ids | Root, OU or account IDs to attach the baseline guardrails SCP to. The usual choice is the organization root, so every member account gets them. SCPs never apply to the management account, whatever you attach them to, which is one reason to keep workloads out of it. | `list(string)` | n/a | yes |
| allowed\_regions | Regions in which member accounts may create regional resources. Global services (IAM, Organizations, Route 53, CloudFront, billing, support...) are exempt. Include the region IAM Identity Center lives in, or nobody will be able to sign in to member accounts through it. | `list(string)` | `[]` | no |
| deny\_iam\_user\_access\_keys | Deny creating IAM users and IAM access keys in member accounts, so people sign in through Identity Center and workloads use roles (OIDC from CI, instance profiles, IRSA). Off by default because some third-party tools still only accept access keys: turn it on once you have checked yours. | `bool` | `false` | no |
| exempt\_principal\_arns | IAM principal ARN patterns exempt from the "protect" and region guardrails, so the baseline itself can still be changed. The default is the role the management account uses to administer member accounts (which is how Terraform reaches them) and the Identity Center admin permission set. Keep this list short: every entry is a way around the guardrails. | `list(string)` | ```[ "arn:aws:iam::*:role/OrganizationAccountAccessRole", "arn:aws:iam::*:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_AdministratorAccess_*" ]``` | no |
| name\_prefix | Prefix for the SCP names, so they are recognisable in the Organizations console. | `string` | `"baseline"` | no |
| region\_target\_ids | Root, OU or account IDs to attach the region restriction to. Usually the same as baseline\_target\_ids. Leave empty to skip the region restriction. | `list(string)` | `[]` | no |
| require\_imdsv2 | Deny launching EC2 instances that allow IMDSv1. IMDSv1 is how SSRF bugs become stolen instance credentials. Off by default only because old AMIs and launch templates may set http\_tokens = optional; a new organization should turn it on. | `bool` | `false` | no |
| suspended\_target\_ids | OU IDs (normally the Suspended OU) that get a deny-everything SCP. Move an account here when it is being retired: nothing in it can run or change, but it still exists until you close it. | `list(string)` | `[]` | no |
| tags | Tags applied to the SCPs. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| baseline\_policy\_id | ID of the baseline guardrails SCP. |
| baseline\_policy\_json | The rendered baseline SCP, for review in a pull request before it is attached to every account. |
| deny\_all\_policy\_id | ID of the deny-all SCP for suspended accounts, or null when not used. |
| region\_policy\_id | ID of the region restriction SCP, or null when it is not attached anywhere. |
<!-- END_TF_DOCS -->
