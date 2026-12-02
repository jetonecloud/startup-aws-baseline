variable "name" {
  description = "Name of the organization trail."
  type        = string
  default     = "org-trail"
}

variable "organization_id" {
  description = "Organization ID (o-xxxxxxxxxx), from the organization module. CloudTrail writes org trail logs under AWSLogs/<org id>/."
  type        = string

  validation {
    condition     = can(regex("^o-[a-z0-9]{10,32}$", var.organization_id))
    error_message = "organization_id must look like o-xxxxxxxxxx."
  }
}

variable "bucket_name" {
  description = "Name of the log bucket in the log archive account. Defaults to <name>-<log archive account id>-<region>, which is globally unique without guessing."
  type        = string
  default     = null
}

variable "glacier_transition_days" {
  description = <<-EOT
    Days before log objects move to S3 Glacier Instant Retrieval. Trail logs
    are written once and read almost never, so this cuts storage cost by
    about two thirds with no change to how you query them.
  EOT
  type        = number
  default     = 90
}

variable "retention_days" {
  description = <<-EOT
    Days to keep logs before they expire. 365 is a common audit
    expectation; set it to what your auditors or customers ask for. 0 keeps
    logs forever.
  EOT
  type        = number
  default     = 365

  validation {
    condition     = var.retention_days == 0 || var.retention_days > var.glacier_transition_days
    error_message = "retention_days must be 0 (forever) or longer than glacier_transition_days."
  }
}

variable "kms_deletion_window_days" {
  description = "Waiting period before the log encryption key is deleted. Deleting it makes every log unreadable, so use the maximum."
  type        = number
  default     = 30
}

variable "tags" {
  description = "Tags applied to every resource this module creates."
  type        = map(string)
  default     = {}
}
