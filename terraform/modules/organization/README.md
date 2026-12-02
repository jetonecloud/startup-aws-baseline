# organization

Creates the AWS Organization, a two-level OU tree, and member accounts.
Run it from the **management account**: the one that pays the bill and
that you will keep empty of workloads.

```hcl
module "organization" {
  source = "../../modules/organization"

  accounts = {
    log_archive = { name = "log-archive", email = "aws+log-archive@example.com", ou = "security" }
    prod        = { name = "prod",        email = "aws+prod@example.com",        ou = "prod" }
    staging     = { name = "staging",     email = "aws+staging@example.com",     ou = "nonprod" }
  }
}
```

## Default OU tree

```
Root
├── Security          log archive, audit
├── Infrastructure    shared networking, CI
├── Workloads
│   ├── Prod
│   └── NonProd
├── Sandbox           developer accounts, looser rules
└── Suspended         deny-all, accounts on their way out
```

## Things to know

- **Already have an organization?** Import it first:
  `terraform import 'module.organization.aws_organizations_organization.this' o-xxxxxxxxxx`.
  Existing OUs and accounts can be imported the same way; see
  [`docs/adopting-an-existing-org.md`](../../../docs/adopting-an-existing-org.md).
- **Account emails are root credentials.** Whoever reads the mailbox can
  reset the root password. Use a group mailbox or plus-addressing.
- **Removing an account from the map does not close it.**
  `close_on_deletion` is hard-coded to `false`. Move the account to
  `Suspended`, then close it in the console when you mean it.
- **New accounts have a default quota.** AWS allows a small number of
  accounts per organization until you ask for more. Creating a dozen on
  day one may hit it.

<!-- BEGIN_TF_DOCS -->
## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| account\_access\_role\_name | Name of the role AWS creates in each new account, trusted by the management account. Kept at the AWS default so the guardrails module's break-glass exemption and AWS's own documentation line up. It can only be set at account creation; changing it later has no effect. | `string` | `"OrganizationAccountAccessRole"` | no |
| accounts | Member accounts to create, keyed by a short name that other modules use to refer to them (for example "log\_archive", "prod"). `ou` is a key in organizational\_units.  `email` must be unique across all of AWS and is the root user's sign-in. Use a group mailbox or plus-addressing (aws+prod@example.com), never one person's inbox: whoever reads it can reset the root password.  Removing an account from this map does NOT close it. close\_on\_deletion is false on purpose; Terraform will try to remove the account from the organization, which AWS only allows once it has its own payment method. Move it to the Suspended OU instead, then close it in the console. | ```map(object({ name = string email = string ou = string iam_user_access_to_billing = optional(bool, false) tags = optional(map(string), {}) }))``` | `{}` | no |
| aws\_service\_access\_principals | Service principals trusted to act across the organization. The defaults are what the rest of this kit needs: CloudTrail for the organization trail, IAM Identity Center for sign-in, and account management so alternate contacts can be set centrally. Add services (for example guardduty.amazonaws.com) when you enable them org-wide. | `list(string)` | ```[ "account.amazonaws.com", "cloudtrail.amazonaws.com", "sso.amazonaws.com" ]``` | no |
| enabled\_policy\_types | Organization policy types to enable on the root. SERVICE\_CONTROL\_POLICY is required by the guardrails module. TAG\_POLICY lets you enforce tag key casing and values; it costs nothing and has no effect until a tag policy is attached. | `list(string)` | ```[ "SERVICE_CONTROL_POLICY", "TAG_POLICY" ]``` | no |
| organizational\_units | Organizational units, keyed by a short name. `parent` is the key of another OU in this map, or null for a top-level OU under the root. Two levels are supported, which is all a startup needs: deeper trees make SCP inheritance hard to reason about.  The default follows the AWS multi-account whitepaper, trimmed: Security (log archive, audit), Infrastructure (shared networking, CI), Workloads/Prod and Workloads/NonProd, Sandbox (developer accounts with looser rules), and Suspended (accounts on their way to being closed). | ```map(object({ name = string parent = optional(string) }))``` | ```{ "infrastructure": { "name": "Infrastructure" }, "nonprod": { "name": "NonProd", "parent": "workloads" }, "prod": { "name": "Prod", "parent": "workloads" }, "sandbox": { "name": "Sandbox" }, "security": { "name": "Security" }, "suspended": { "name": "Suspended" }, "workloads": { "name": "Workloads" } }``` | no |
| tags | Tags applied to every OU and account this module creates. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| account\_ids | Map of account key (from accounts) to account ID. Pass this to identity-center as account\_ids. |
| management\_account\_id | Account ID of the management account (the one running this module). |
| organization\_arn | The organization ARN. |
| organization\_id | The organization ID (o-xxxxxxxxxx). Used in the CloudTrail bucket policy and aws:PrincipalOrgID conditions. |
| ou\_ids | Map of OU key (from organizational\_units) to OU ID. |
| root\_id | ID of the organization root (r-xxxx). SCPs attached here apply to every member account, never to the management account. |
<!-- END_TF_DOCS -->
