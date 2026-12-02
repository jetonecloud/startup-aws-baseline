# What this costs

Prices are us-east-1 list prices at the time of writing. Check the AWS
pricing pages for your region; several of these differ by 10–30% outside
the US.

## Free

- AWS Organizations, OUs, SCPs, tag policies.
- IAM Identity Center, permission sets, groups, assignments.
- The first copy of management events in CloudTrail (the org trail is
  that copy, as long as no other trail in the org also records
  management events).
- VPCs, subnets, route tables, internet and egress-only gateways,
  S3 and DynamoDB gateway endpoints.

## Small

- **CloudTrail log storage.** S3 Standard for 90 days, then Glacier
  Instant Retrieval. A startup organization usually produces well under
  10 GB a month of trail logs.
- **KMS.** $1/month for the trail's key, plus requests; the S3 Bucket
  Key cuts those by up to 99%.
- **VPC flow logs**, REJECT only, 30 days in CloudWatch Logs. Usually
  cents. `ALL` traffic can be dollars a day.

## Opt-in, and fixed

| Item | Price | Where |
|---|---|---|
| Interface endpoint | $0.01/hour per AZ (~$7.30/month) + $0.01/GB | `vpc.interface_endpoints` |
| NAT gateway | $0.045/hour (~$32.85/month) + $0.045/GB | `vpc.nat_mode` |
| Public IPv4 address | $0.005/hour (~$3.65/month) | anything you give a public IP |

## What makes these numbers wrong

- **Another trail recording management events.** A second copy is
  billed at $2.00 per 100,000 events. Check for old account-level trails
  after adopting an existing organization.
- **CloudTrail data events.** Not enabled here. If you turn them on for a
  busy S3 bucket they can cost more than the rest of your account.
- **Cross-AZ traffic.** $0.01/GB each way between AZs. A chatty service
  spread over two AZs pays this whatever the VPC looks like.
- **Flow logs at `ALL`.**
