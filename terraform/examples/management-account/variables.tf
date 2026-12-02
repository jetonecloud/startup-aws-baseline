variable "region" {
  description = "Home region: where the trail, the log bucket and IAM Identity Center live. Must be in allowed_regions."
  type        = string
  default     = "us-east-1"
}

variable "allowed_regions" {
  description = "Regions member accounts may use. Everything else is denied by SCP (global services excepted)."
  type        = list(string)
  default     = ["us-east-1"]
}

variable "accounts" {
  description = "Member accounts to create. Must include one keyed log_archive in the security OU. See the organization module for the fields."
  type = map(object({
    name                       = string
    email                      = string
    ou                         = string
    iam_user_access_to_billing = optional(bool, false)
    tags                       = optional(map(string), {})
  }))

  validation {
    condition     = contains(keys(var.accounts), "log_archive")
    error_message = "accounts must include a log_archive account: the organization trail writes there."
  }
}

variable "assignments" {
  description = "Identity Center assignments: which group gets which permission set in which accounts (by key)."
  type = list(object({
    group          = string
    permission_set = string
    accounts       = list(string)
  }))
  default = []
}

variable "identity_center_enabled" {
  description = <<-EOT
    Set to true once you have enabled IAM Identity Center in the console
    (there is no API for it). Until then the identity-center module is
    skipped, so the rest of the baseline can be applied first.
  EOT
  type        = bool
  default     = false
}

variable "require_imdsv2" {
  description = "Deny EC2 instances that allow IMDSv1. Recommended for a new organization."
  type        = bool
  default     = true
}

variable "deny_iam_user_access_keys" {
  description = "Deny IAM users and access keys in member accounts. Turn on once your tools all use roles."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags applied to everything."
  type        = map(string)
  default     = {}
}
