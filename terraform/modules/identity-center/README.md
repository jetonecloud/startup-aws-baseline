# identity-center

IAM Identity Center permission sets, groups and account assignments. One
sign-in page for every account, credentials that expire, and no IAM users.

```hcl
module "identity_center" {
  source = "../../modules/identity-center"

  account_ids = module.organization.account_ids

  assignments = [
    { group = "aws-admins",    permission_set = "AdministratorAccess", accounts = ["prod", "staging", "log_archive"] },
    { group = "aws-engineers", permission_set = "PowerUserAccess",     accounts = ["staging"] },
    { group = "aws-engineers", permission_set = "ReadOnlyAccess",      accounts = ["prod"] },
    { group = "aws-billing",   permission_set = "Billing",             accounts = ["prod", "staging"] },
  ]
}
```

## Before you run it

**Enable IAM Identity Center by hand, once,** in the management account
(console → IAM Identity Center → Enable). AWS has no API that creates an
organization instance, so Terraform cannot do this step. Choose the region
deliberately: moving it later means deleting the instance and every
assignment.

## Defaults

| Permission set | Session | Policy |
|---|---|---|
| `AdministratorAccess` | 1 hour | `AdministratorAccess` |
| `PowerUserAccess` | 4 hours | `PowerUserAccess` (no IAM, no Organizations) |
| `ReadOnlyAccess` | 8 hours | `ReadOnlyAccess` |
| `Billing` | 4 hours | `job-function/Billing` |

Groups `aws-admins`, `aws-engineers`, `aws-readonly` and `aws-billing` are
created in the Identity Center directory. If your groups come from Google
Workspace, Okta or Entra ID over SCIM, set `existing = true` on them and
they are looked up by display name instead.

## Things to know

- **Access goes to groups, never to people.** Offboarding is removing
  someone from a group in your identity provider, not a Terraform run.
- **Assignments refer to accounts by key**, not ID, so they can be planned
  in the same run that creates the accounts.
- **The management account is not in `account_ids` by default.** Assign
  it explicitly, and only to admins.

<!-- BEGIN_TF_DOCS -->
## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| account\_ids | Map of account key to account ID, usually the organization module's account\_ids output. Assignments refer to accounts by key, so the plan is readable and the keys are known before the accounts exist. | `map(string)` | n/a | yes |
| assignments | Who gets which permission set where. Each entry gives `group` the `permission_set` in every account listed in `accounts` (keys of account\_ids). | ```list(object({ group = string permission_set = string accounts = list(string) }))``` | `[]` | no |
| groups | Groups that receive access, keyed by display name. Access is always granted to groups, never to individual users, so onboarding and offboarding is a group membership change rather than a Terraform run.  Set `existing = true` for groups that already exist in the identity store, typically because they are synced from Google Workspace, Okta or Entra ID over SCIM. Those are looked up, not created. Otherwise the group is created in the Identity Center directory and you add people to it in the console. | ```map(object({ description = optional(string) existing = optional(bool, false) }))``` | ```{ "aws-admins": { "description": "Can change the baseline. Keep this to two or three people." }, "aws-billing": { "description": "Billing and cost access." }, "aws-engineers": { "description": "Day-to-day engineering access." }, "aws-readonly": { "description": "Read-only access, for on-call and support." } }``` | no |
| permission\_sets | Permission sets, keyed by name. Each becomes a role in every account it is assigned to. Session durations are deliberately short for admin and longer for read-only, so the dangerous role is the inconvenient one.  `managed_policy_arns` are AWS managed policies. `inline_policy` is an optional JSON policy document for anything they do not cover. | ```map(object({ description = string session_duration = optional(string, "PT4H") managed_policy_arns = optional(list(string), []) inline_policy = optional(string) }))``` | ```{ "AdministratorAccess": { "description": "Full access. For changing the baseline and break-glass.", "managed_policy_arns": [ "arn:aws:iam::aws:policy/AdministratorAccess" ], "session_duration": "PT1H" }, "Billing": { "description": "Billing and cost management only. For finance.", "managed_policy_arns": [ "arn:aws:iam::aws:policy/job-function/Billing" ], "session_duration": "PT4H" }, "PowerUserAccess": { "description": "Everything except IAM and Organizations. Day-to-day engineering.", "managed_policy_arns": [ "arn:aws:iam::aws:policy/PowerUserAccess" ], "session_duration": "PT4H" }, "ReadOnlyAccess": { "description": "Read-only across services. Debugging and on-call.", "managed_policy_arns": [ "arn:aws:iam::aws:policy/ReadOnlyAccess" ], "session_duration": "PT8H" } }``` | no |
| tags | Tags applied to the permission sets. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| assignments | Every (group, permission set, account) assignment this module manages, as "group\|permission\_set\|account" keys. |
| group\_ids | Map of group display name to identity store group ID. |
| identity\_store\_id | ID of the Identity Center identity store, where users and groups live. |
| instance\_arn | ARN of the IAM Identity Center instance. |
| permission\_set\_arns | Map of permission set name to ARN. |
<!-- END_TF_DOCS -->
