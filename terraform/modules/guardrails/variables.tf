variable "name_prefix" {
  description = "Prefix for the SCP names, so they are recognisable in the Organizations console."
  type        = string
  default     = "baseline"
}

variable "baseline_target_ids" {
  description = <<-EOT
    Root, OU or account IDs to attach the baseline guardrails SCP to. The
    usual choice is the organization root, so every member account gets
    them. SCPs never apply to the management account, whatever you attach
    them to, which is one reason to keep workloads out of it.
  EOT
  type        = list(string)

  validation {
    condition     = length(var.baseline_target_ids) > 0
    error_message = "Attach the baseline guardrails to at least one target (usually the root ID)."
  }
}

variable "region_target_ids" {
  description = <<-EOT
    Root, OU or account IDs to attach the region restriction to. Usually the
    same as baseline_target_ids. Leave empty to skip the region restriction.
  EOT
  type        = list(string)
  default     = []
}

variable "allowed_regions" {
  description = <<-EOT
    Regions in which member accounts may create regional resources. Global
    services (IAM, Organizations, Route 53, CloudFront, billing, support...)
    are exempt. Include the region IAM Identity Center lives in, or nobody
    will be able to sign in to member accounts through it.
  EOT
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for r in var.allowed_regions : can(regex("^[a-z]{2}(-gov)?-[a-z]+-[0-9]$", r))])
    error_message = "allowed_regions must be region codes such as us-east-1 or eu-west-1."
  }
}

variable "suspended_target_ids" {
  description = <<-EOT
    OU IDs (normally the Suspended OU) that get a deny-everything SCP.
    Move an account here when it is being retired: nothing in it can run
    or change, but it still exists until you close it.
  EOT
  type        = list(string)
  default     = []
}

variable "exempt_principal_arns" {
  description = <<-EOT
    IAM principal ARN patterns exempt from the "protect" and region
    guardrails, so the baseline itself can still be changed. The default is
    the role the management account uses to administer member accounts
    (which is how Terraform reaches them) and the Identity Center admin
    permission set. Keep this list short: every entry is a way around the
    guardrails.
  EOT
  type        = list(string)
  default = [
    "arn:aws:iam::*:role/OrganizationAccountAccessRole",
    "arn:aws:iam::*:role/aws-reserved/sso.amazonaws.com/*/AWSReservedSSO_AdministratorAccess_*",
  ]
}

variable "deny_iam_user_access_keys" {
  description = <<-EOT
    Deny creating IAM users and IAM access keys in member accounts, so
    people sign in through Identity Center and workloads use roles (OIDC
    from CI, instance profiles, IRSA). Off by default because some
    third-party tools still only accept access keys: turn it on once you
    have checked yours.
  EOT
  type        = bool
  default     = false
}

variable "require_imdsv2" {
  description = <<-EOT
    Deny launching EC2 instances that allow IMDSv1. IMDSv1 is how SSRF bugs
    become stolen instance credentials. Off by default only because old AMIs
    and launch templates may set http_tokens = optional; a new organization
    should turn it on.
  EOT
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags applied to the SCPs."
  type        = map(string)
  default     = {}
}
