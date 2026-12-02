# vpc

A VPC for a workload account that, by default, has **no NAT gateway and
no fixed monthly cost**.

A NAT gateway costs about $33 a month per AZ before it processes a single
byte, plus $0.045 per GB. For many startups it is the largest line on the
networking bill, and most of what flows through it is traffic to S3,
DynamoDB, ECR and CloudWatch that never needed to touch the internet.

This module routes that traffic around NAT:

| Traffic from private subnets | Path | Cost |
|---|---|---|
| S3, DynamoDB | Gateway endpoints | Free |
| Internet over IPv6 | Egress-only internet gateway | Free (normal data transfer) |
| Other AWS APIs (ECR, logs, STS...) | Interface endpoints you list | ~$7.30/endpoint/AZ/month |
| Internet over IPv4 | NAT gateway, only if `nat_mode` is set | ~$33/month each + data |

```hcl
module "vpc" {
  source = "../../modules/vpc"

  name       = "prod"
  cidr_block = "10.10.0.0/16"

  # Add these only for services your workloads call and that cannot be
  # reached over IPv6 yet.
  interface_endpoints = ["ecr.api", "ecr.dkr", "logs", "sts"]
}
```

`estimated_fixed_monthly_cost_usd` tells you what the configuration costs
before data charges, so the trade-off is visible in the plan output.

## Layout

Per AZ: one public `/20` (for load balancers; nothing gets a public IPv4
address automatically) and one private `/20`. Both are dual-stack by
default. The default security group has every rule removed.

## When you need NAT anyway

Set `nat_mode = "single"` (one gateway, ~$33/month, one AZ's outage takes
IPv4 egress down) or `"per_az"`. Typical reasons: a third-party API that is
IPv4-only, a package mirror without IPv6, or a webhook target that
allowlists your egress IP. See [`docs/no-nat.md`](../../../docs/no-nat.md)
for how to tell.

## Things to know

- **IPv6 egress depends on the destination.** Plenty of large services
  (GitHub.com has long been one) publish no AAAA record. Check what your
  workloads call before you commit to `nat_mode = "none"` in production;
  [`docs/no-nat.md`](../../../docs/no-nat.md) shows how.
- **Lambda in a VPC and IPv6** need `ipv6_allowed_for_dual_stack = true` on
  the function's `vpc_config`.
- **Flow logs record REJECT traffic only by default**, kept 30 days. `ALL`
  is available and can cost more than the VPC.

<!-- BEGIN_TF_DOCS -->
## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| name | Name prefix for the VPC and everything in it. | `string` | n/a | yes |
| az\_count | Number of availability zones to spread subnets across. Two is enough for most startups; three if you run anything quorum-based. | `number` | `2` | no |
| cidr\_block | IPv4 CIDR for the VPC. A /16 gives each subnet a /20 (4,091 usable addresses). Pick ranges that do not overlap across accounts, so peering or a Transit Gateway stays possible later: for example 10.10.0.0/16 for prod and 10.20.0.0/16 for staging. | `string` | `"10.0.0.0/16"` | no |
| flow\_logs\_enabled | Send VPC flow logs (rejected traffic only by default) to CloudWatch Logs. | `bool` | `true` | no |
| flow\_logs\_kms\_key\_arn | Optional KMS key for the flow log group. CloudWatch Logs encrypts at rest without one; a customer key adds a key policy to maintain. | `string` | `null` | no |
| flow\_logs\_retention\_days | CloudWatch retention for flow logs. | `number` | `30` | no |
| flow\_logs\_traffic\_type | ACCEPT, REJECT or ALL. REJECT is the cheap default that still shows you what is being blocked; ALL can cost more than the VPC. | `string` | `"REJECT"` | no |
| interface\_endpoints | AWS services to reach privately through interface endpoints, by service name suffix (for example "ecr.api", "ecr.dkr", "logs", "sts", "secretsmanager", "ssm"). Each costs about $7.30/month per AZ plus $0.01/GB (us-east-1). With nat\_mode = "none" these are how private workloads reach AWS APIs that do not support IPv6 yet. | `list(string)` | `[]` | no |
| ipv6\_enabled | Give the VPC and every subnet an Amazon-provided IPv6 range, and route private subnets' IPv6 traffic through an egress-only internet gateway. The egress-only gateway is free and has no data processing charge, so anything reachable over IPv6 needs no NAT gateway at all. | `bool` | `true` | no |
| nat\_mode | IPv4 internet egress for private subnets.  "none"   - no NAT gateway. Private subnets reach S3 and DynamoDB through            free gateway endpoints, AWS services through any interface            endpoints you list, and the internet over IPv6. $0/month. "single" - one NAT gateway in the first AZ. About $33/month plus            $0.045/GB processed (us-east-1). An AZ outage takes egress            down for every AZ. "per\_az" - one NAT gateway per AZ. About $33/month each, plus data.  Start with "none". Switch when something you depend on is IPv4-only and has no VPC endpoint. | `string` | `"none"` | no |
| tags | Tags applied to every resource this module creates. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| azs | Availability zones in use, in subnet order. |
| cidr\_block | IPv4 CIDR of the VPC. |
| endpoint\_security\_group\_id | Security group on the interface endpoints, or null when there are none. |
| estimated\_fixed\_monthly\_cost\_usd | Rough fixed monthly cost of this VPC before data charges, at us-east-1 list prices: NAT gateways ($32.85 each) and interface endpoints ($7.30 per endpoint per AZ). Gateway endpoints, the egress-only gateway and the VPC itself are free. An estimate for planning, not a bill. |
| ipv6\_cidr\_block | Amazon-provided IPv6 /56 of the VPC, or null when IPv6 is off. |
| nat\_gateway\_count | Number of NAT gateways created by nat\_mode. |
| private\_route\_table\_ids | Private route table IDs, one per AZ. Add peering or Transit Gateway routes here. |
| private\_subnet\_ids | Private subnet IDs, one per AZ. For everything else. |
| public\_subnet\_ids | Public subnet IDs, one per AZ. For load balancers. |
| vpc\_id | ID of the VPC. |
<!-- END_TF_DOCS -->
