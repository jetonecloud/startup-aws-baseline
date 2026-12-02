variable "permission_sets" {
  description = <<-EOT
    Permission sets, keyed by name. Each becomes a role in every account it
    is assigned to. Session durations are deliberately short for admin and
    longer for read-only, so the dangerous role is the inconvenient one.

    `managed_policy_arns` are AWS managed policies. `inline_policy` is an
    optional JSON policy document for anything they do not cover.
  EOT
  type = map(object({
    description         = string
    session_duration    = optional(string, "PT4H")
    managed_policy_arns = optional(list(string), [])
    inline_policy       = optional(string)
  }))
  default = {
    AdministratorAccess = {
      description         = "Full access. For changing the baseline and break-glass."
      session_duration    = "PT1H"
      managed_policy_arns = ["arn:aws:iam::aws:policy/AdministratorAccess"]
    }
    PowerUserAccess = {
      description         = "Everything except IAM and Organizations. Day-to-day engineering."
      session_duration    = "PT4H"
      managed_policy_arns = ["arn:aws:iam::aws:policy/PowerUserAccess"]
    }
    ReadOnlyAccess = {
      description         = "Read-only across services. Debugging and on-call."
      session_duration    = "PT8H"
      managed_policy_arns = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
    }
    Billing = {
      description         = "Billing and cost management only. For finance."
      session_duration    = "PT4H"
      managed_policy_arns = ["arn:aws:iam::aws:policy/job-function/Billing"]
    }
  }

  validation {
    condition     = alltrue([for ps in values(var.permission_sets) : can(regex("^PT([1-9]|1[0-2])H$", ps.session_duration))])
    error_message = "session_duration must be an ISO-8601 whole-hour duration between PT1H and PT12H."
  }

  validation {
    condition     = alltrue([for ps in values(var.permission_sets) : ps.inline_policy == null || can(jsondecode(ps.inline_policy))])
    error_message = "inline_policy must be a JSON policy document."
  }
}

variable "groups" {
  description = <<-EOT
    Groups that receive access, keyed by display name. Access is always
    granted to groups, never to individual users, so onboarding and
    offboarding is a group membership change rather than a Terraform run.

    Set `existing = true` for groups that already exist in the identity
    store, typically because they are synced from Google Workspace, Okta or
    Entra ID over SCIM. Those are looked up, not created. Otherwise the
    group is created in the Identity Center directory and you add people to
    it in the console.
  EOT
  type = map(object({
    description = optional(string)
    existing    = optional(bool, false)
  }))
  default = {
    "aws-admins"    = { description = "Can change the baseline. Keep this to two or three people." }
    "aws-engineers" = { description = "Day-to-day engineering access." }
    "aws-readonly"  = { description = "Read-only access, for on-call and support." }
    "aws-billing"   = { description = "Billing and cost access." }
  }
}

variable "account_ids" {
  description = <<-EOT
    Map of account key to account ID, usually the organization module's
    account_ids output. Assignments refer to accounts by key, so the plan
    is readable and the keys are known before the accounts exist.
  EOT
  type        = map(string)
}

variable "assignments" {
  description = <<-EOT
    Who gets which permission set where. Each entry gives `group` the
    `permission_set` in every account listed in `accounts` (keys of
    account_ids).
  EOT
  type = list(object({
    group          = string
    permission_set = string
    accounts       = list(string)
  }))
  default = []
}

variable "tags" {
  description = "Tags applied to the permission sets."
  type        = map(string)
  default     = {}
}
