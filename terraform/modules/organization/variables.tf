variable "aws_service_access_principals" {
  description = <<-EOT
    Service principals trusted to act across the organization. The defaults
    are what the rest of this kit needs: CloudTrail for the organization
    trail, IAM Identity Center for sign-in, and account management so
    alternate contacts can be set centrally. Add services (for example
    guardduty.amazonaws.com) when you enable them org-wide.
  EOT
  type        = list(string)
  default = [
    "account.amazonaws.com",
    "cloudtrail.amazonaws.com",
    "sso.amazonaws.com",
  ]
}

variable "enabled_policy_types" {
  description = <<-EOT
    Organization policy types to enable on the root. SERVICE_CONTROL_POLICY
    is required by the guardrails module. TAG_POLICY lets you enforce tag
    key casing and values; it costs nothing and has no effect until a tag
    policy is attached.
  EOT
  type        = list(string)
  default     = ["SERVICE_CONTROL_POLICY", "TAG_POLICY"]

  validation {
    condition     = contains(var.enabled_policy_types, "SERVICE_CONTROL_POLICY")
    error_message = "SERVICE_CONTROL_POLICY must be enabled: the guardrails module depends on it."
  }
}

variable "organizational_units" {
  description = <<-EOT
    Organizational units, keyed by a short name. `parent` is the key of
    another OU in this map, or null for a top-level OU under the root. Two
    levels are supported, which is all a startup needs: deeper trees make
    SCP inheritance hard to reason about.

    The default follows the AWS multi-account whitepaper, trimmed:
    Security (log archive, audit), Infrastructure (shared networking, CI),
    Workloads/Prod and Workloads/NonProd, Sandbox (developer accounts with
    looser rules), and Suspended (accounts on their way to being closed).
  EOT
  type = map(object({
    name   = string
    parent = optional(string)
  }))
  default = {
    security       = { name = "Security" }
    infrastructure = { name = "Infrastructure" }
    workloads      = { name = "Workloads" }
    prod           = { name = "Prod", parent = "workloads" }
    nonprod        = { name = "NonProd", parent = "workloads" }
    sandbox        = { name = "Sandbox" }
    suspended      = { name = "Suspended" }
  }

  validation {
    condition = alltrue([
      for k, ou in var.organizational_units :
      ou.parent == null ? true : (
        contains(keys(var.organizational_units), ou.parent) &&
        try(var.organizational_units[ou.parent].parent, null) == null
      )
    ])
    error_message = "Each OU's parent must be the key of a top-level OU in this map (two levels at most)."
  }
}

variable "accounts" {
  description = <<-EOT
    Member accounts to create, keyed by a short name that other modules use
    to refer to them (for example "log_archive", "prod"). `ou` is a key in
    organizational_units.

    `email` must be unique across all of AWS and is the root user's sign-in.
    Use a group mailbox or plus-addressing (aws+prod@example.com), never one
    person's inbox: whoever reads it can reset the root password.

    Removing an account from this map does NOT close it. close_on_deletion
    is false on purpose; Terraform will try to remove the account from the
    organization, which AWS only allows once it has its own payment method.
    Move it to the Suspended OU instead, then close it in the console.
  EOT
  type = map(object({
    name                       = string
    email                      = string
    ou                         = string
    iam_user_access_to_billing = optional(bool, false)
    tags                       = optional(map(string), {})
  }))
  default = {}

  validation {
    condition     = length(distinct([for a in values(var.accounts) : lower(a.email)])) == length(var.accounts)
    error_message = "Account emails must be unique."
  }

  validation {
    condition     = alltrue([for a in values(var.accounts) : can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", a.email))])
    error_message = "Every account needs a valid email address."
  }
}

variable "account_access_role_name" {
  description = <<-EOT
    Name of the role AWS creates in each new account, trusted by the
    management account. Kept at the AWS default so the guardrails module's
    break-glass exemption and AWS's own documentation line up. It can only
    be set at account creation; changing it later has no effect.
  EOT
  type        = string
  default     = "OrganizationAccountAccessRole"
}

variable "tags" {
  description = "Tags applied to every OU and account this module creates."
  type        = map(string)
  default     = {}
}
