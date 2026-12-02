variable "account_id" {
  description = "The workload account to build the VPC in (from the management-account example's account_ids output)."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "account_id must be a 12-digit AWS account ID."
  }
}

variable "region" {
  description = "Region for the VPC. Must be one of the guardrails' allowed_regions."
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Name for the VPC, usually the environment."
  type        = string
}

variable "cidr_block" {
  description = "IPv4 CIDR. Give each account its own non-overlapping /16."
  type        = string
}

variable "nat_mode" {
  description = "none, single, or per_az. See the vpc module README for the cost of each."
  type        = string
  default     = "none"
}

variable "interface_endpoints" {
  description = "Interface endpoints for AWS APIs your private workloads call (~$7.30/endpoint/AZ/month)."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags applied to everything."
  type        = map(string)
  default     = {}
}
