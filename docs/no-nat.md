# Running without a NAT gateway

The `vpc` module's default, `nat_mode = "none"`, means private subnets
have no IPv4 route to the internet. They still reach:

| Destination | How | Cost |
|---|---|---|
| S3 (same region) | Gateway endpoint | Free |
| DynamoDB (same region) | Gateway endpoint | Free |
| Anything with an IPv6 address | Egress-only internet gateway | Normal data transfer only |
| AWS APIs you list | Interface endpoints | ~$7.30/endpoint/AZ/month + $0.01/GB |

## Will my workload work?

Make a list of every hostname your workload calls at runtime and at
start-up: package registries, container registries, SaaS APIs, webhooks,
OAuth providers, telemetry. Then, for each one:

```sh
dig +short AAAA api.example.com
```

- **An AAAA record:** reachable over IPv6. Make sure your runtime prefers
  IPv6 or at least falls back to it (most do).
- **No AAAA record, and it is an AWS service:** add its interface
  endpoint (`ecr.api`, `ecr.dkr`, `logs`, `sts`, `secretsmanager`,
  `ssm`, `kms`...).
- **No AAAA record, and it is not AWS:** you need NAT, or a proxy that
  has it. Set `nat_mode = "single"`.

Run the workload in a staging account with `nat_mode = "none"` before
deciding for production. Connection timeouts to a specific host are the
symptom; VPC flow logs (REJECT, on by default) will not show them,
because there is no route rather than a rejection.

## Common setups

**ECS Fargate or EKS on private subnets, images in ECR:**
`interface_endpoints = ["ecr.api", "ecr.dkr", "logs", "sts"]`. Image
layers come from S3 through the free gateway endpoint. About $58/month
for two AZs, against about $66/month plus data for two NAT gateways.

**Lambda that only talks to DynamoDB and S3:** no endpoints at all.
Better still, do not put it in a VPC.

**Anything that calls a third-party API with an IP allowlist:** you need
a fixed egress IP, which means NAT. Use `"single"` unless that API is on
your critical path.

## Switching later

Changing `nat_mode` from `"none"` to `"single"` adds a NAT gateway, an
Elastic IP and one route per private route table. Nothing is replaced and
existing connections are unaffected. Going back removes them.
