variable "name" {
  description = "Name prefix for the VPC and everything in it."
  type        = string
}

variable "cidr_block" {
  description = <<-EOT
    IPv4 CIDR for the VPC. A /16 gives each subnet a /20 (4,091 usable
    addresses). Pick ranges that do not overlap across accounts, so peering
    or a Transit Gateway stays possible later: for example 10.10.0.0/16 for
    prod and 10.20.0.0/16 for staging.
  EOT
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.cidr_block, 0)) && tonumber(split("/", var.cidr_block)[1]) <= 20
    error_message = "cidr_block must be a valid IPv4 CIDR of /20 or larger."
  }
}

variable "az_count" {
  description = "Number of availability zones to spread subnets across. Two is enough for most startups; three if you run anything quorum-based."
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 4
    error_message = "az_count must be between 2 and 4."
  }
}

variable "ipv6_enabled" {
  description = <<-EOT
    Give the VPC and every subnet an Amazon-provided IPv6 range, and route
    private subnets' IPv6 traffic through an egress-only internet gateway.
    The egress-only gateway is free and has no data processing charge, so
    anything reachable over IPv6 needs no NAT gateway at all.
  EOT
  type        = bool
  default     = true
}

variable "nat_mode" {
  description = <<-EOT
    IPv4 internet egress for private subnets.

    "none"   - no NAT gateway. Private subnets reach S3 and DynamoDB through
               free gateway endpoints, AWS services through any interface
               endpoints you list, and the internet over IPv6. $0/month.
    "single" - one NAT gateway in the first AZ. About $33/month plus
               $0.045/GB processed (us-east-1). An AZ outage takes egress
               down for every AZ.
    "per_az" - one NAT gateway per AZ. About $33/month each, plus data.

    Start with "none". Switch when something you depend on is IPv4-only and
    has no VPC endpoint.
  EOT
  type        = string
  default     = "none"

  validation {
    condition     = contains(["none", "single", "per_az"], var.nat_mode)
    error_message = "nat_mode must be none, single, or per_az."
  }
}

variable "interface_endpoints" {
  description = <<-EOT
    AWS services to reach privately through interface endpoints, by service
    name suffix (for example "ecr.api", "ecr.dkr", "logs", "sts",
    "secretsmanager", "ssm"). Each costs about $7.30/month per AZ plus
    $0.01/GB (us-east-1). With nat_mode = "none" these are how private
    workloads reach AWS APIs that do not support IPv6 yet.
  EOT
  type        = list(string)
  default     = []
}

variable "flow_logs_enabled" {
  description = "Send VPC flow logs (rejected traffic only by default) to CloudWatch Logs."
  type        = bool
  default     = true
}

variable "flow_logs_traffic_type" {
  description = "ACCEPT, REJECT or ALL. REJECT is the cheap default that still shows you what is being blocked; ALL can cost more than the VPC."
  type        = string
  default     = "REJECT"

  validation {
    condition     = contains(["ACCEPT", "REJECT", "ALL"], var.flow_logs_traffic_type)
    error_message = "flow_logs_traffic_type must be ACCEPT, REJECT, or ALL."
  }
}

variable "flow_logs_retention_days" {
  description = "CloudWatch retention for flow logs."
  type        = number
  default     = 30
}

variable "flow_logs_kms_key_arn" {
  description = "Optional KMS key for the flow log group. CloudWatch Logs encrypts at rest without one; a customer key adds a key policy to maintain."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags applied to every resource this module creates."
  type        = map(string)
  default     = {}
}
