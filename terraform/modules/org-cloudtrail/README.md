# org-cloudtrail

One CloudTrail trail for the whole organization. The trail lives in the
management account. The logs land in a bucket in the **log archive**
account, which nobody in the workload accounts can reach.

```hcl
provider "aws" {
  region = "us-east-1" # management account
}

provider "aws" {
  alias  = "log_archive"
  region = "us-east-1"
  assume_role {
    role_arn = "arn:aws:iam::${module.organization.account_ids["log_archive"]}:role/OrganizationAccountAccessRole"
  }
}

module "org_cloudtrail" {
  source = "../../modules/org-cloudtrail"
  providers = {
    aws             = aws
    aws.log_archive = aws.log_archive
  }

  organization_id = module.organization.organization_id
}
```

## What you get

- A multi-region organization trail with global service events and log
  file validation (tampering is detectable with
  `aws cloudtrail validate-logs`).
- A bucket with versioning, SSE-KMS with an S3 Bucket Key, all four
  public access block settings, ACLs disabled, TLS required, and **no
  manual deletion of log objects by anyone**, admins included.
- CloudTrail's access to the bucket and key scoped to this trail with
  `aws:SourceArn`, as AWS recommends against the confused-deputy problem.
- Logs move to Glacier Instant Retrieval after 90 days and expire after
  365 (both configurable; `retention_days = 0` keeps them forever).

## Cost

Management events from the first copy of a trail are free. You pay for
S3 storage and KMS requests, which the Bucket Key keeps small: for a
startup's organization, typically a few dollars a month. Data events
(S3 object reads, Lambda invokes) are **not** enabled; they are billed
per event and can cost more than everything else here combined.

## Things to know

- **`terraform destroy` will not delete the logs.** `force_destroy` is
  false and the bucket policy denies object deletion. That is the point.
- **This module cannot be `terraform validate`d on its own**, because it
  takes an aliased provider. The `management-account` example validates
  it, and `terraform test` covers it.
- **Member accounts cannot stop the org trail.** They can still create
  their own trails; the guardrails module stops them deleting those.

<!-- BEGIN_TF_DOCS -->
## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| organization\_id | Organization ID (o-xxxxxxxxxx), from the organization module. CloudTrail writes org trail logs under AWSLogs/<org id>/. | `string` | n/a | yes |
| bucket\_name | Name of the log bucket in the log archive account. Defaults to <name>-<log archive account id>-<region>, which is globally unique without guessing. | `string` | `null` | no |
| glacier\_transition\_days | Days before log objects move to S3 Glacier Instant Retrieval. Trail logs are written once and read almost never, so this cuts storage cost by about two thirds with no change to how you query them. | `number` | `90` | no |
| kms\_deletion\_window\_days | Waiting period before the log encryption key is deleted. Deleting it makes every log unreadable, so use the maximum. | `number` | `30` | no |
| name | Name of the organization trail. | `string` | `"org-trail"` | no |
| retention\_days | Days to keep logs before they expire. 365 is a common audit expectation; set it to what your auditors or customers ask for. 0 keeps logs forever. | `number` | `365` | no |
| tags | Tags applied to every resource this module creates. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| bucket\_arn | ARN of the log bucket. Point Athena or your SIEM here. |
| bucket\_name | Name of the log bucket in the log archive account. |
| kms\_key\_arn | ARN of the KMS key that encrypts the logs. Anyone reading the logs needs kms:Decrypt on it. |
| trail\_arn | ARN of the organization trail. |
<!-- END_TF_DOCS -->
