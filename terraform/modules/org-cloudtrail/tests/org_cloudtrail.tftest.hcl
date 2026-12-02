# Run with: cd terraform/modules/org-cloudtrail && terraform test
#
# No AWS credentials needed: both providers are mocked.

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { account_id = "111111111111" }
  }
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
  # The policy documents are rendered by the default provider. Their
  # statements are asserted directly; the JSON only has to be valid.
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
}

mock_provider "aws" {
  alias = "log_archive"

  mock_data "aws_caller_identity" {
    defaults = { account_id = "444444444444" }
  }
  mock_resource "aws_s3_bucket" {
    defaults = { arn = "arn:aws:s3:::org-trail-444444444444-us-east-1" }
  }
  mock_resource "aws_kms_key" {
    defaults = { arn = "arn:aws:kms:us-east-1:444444444444:key/11111111-1111-1111-1111-111111111111" }
  }
}

variables {
  organization_id = "o-exampleorg1"
}

run "trail_covers_the_whole_organization" {
  command = plan

  assert {
    condition     = aws_cloudtrail.this.is_organization_trail
    error_message = "The trail must be an organization trail."
  }

  assert {
    condition     = aws_cloudtrail.this.is_multi_region_trail && aws_cloudtrail.this.include_global_service_events
    error_message = "The trail must record every region and global services (IAM, STS, Organizations)."
  }

  assert {
    condition     = aws_cloudtrail.this.enable_log_file_validation
    error_message = "Log file validation must be on, so tampering is detectable."
  }
}

run "logs_land_in_the_log_archive_account" {
  command = plan

  assert {
    condition     = aws_s3_bucket.logs.bucket == "org-trail-444444444444-us-east-1"
    error_message = "The default bucket name must include the log archive account ID and region."
  }

  assert {
    condition     = aws_s3_bucket.logs.force_destroy == false
    error_message = "terraform destroy must never delete audit logs."
  }

  assert {
    condition     = aws_kms_key.logs.enable_key_rotation
    error_message = "The log key must rotate."
  }
}

run "bucket_is_locked_down" {
  command = plan

  assert {
    condition = (
      aws_s3_bucket_public_access_block.logs.block_public_acls &&
      aws_s3_bucket_public_access_block.logs.block_public_policy &&
      aws_s3_bucket_public_access_block.logs.ignore_public_acls &&
      aws_s3_bucket_public_access_block.logs.restrict_public_buckets
    )
    error_message = "All four public access block settings must be on."
  }

  assert {
    condition     = aws_s3_bucket_versioning.logs.versioning_configuration[0].status == "Enabled"
    error_message = "Versioning must be on."
  }

  assert {
    condition     = aws_s3_bucket_ownership_controls.logs.rule[0].object_ownership == "BucketOwnerEnforced"
    error_message = "ACLs must be disabled (BucketOwnerEnforced)."
  }
}

run "bucket_policy_scopes_cloudtrail_and_denies_deletion" {
  command = plan

  assert {
    condition = contains(
      [for s in data.aws_iam_policy_document.bucket.statement : s.sid],
      "DenyLogDeletion"
    )
    error_message = "The bucket policy must deny deleting log objects."
  }

  assert {
    condition = alltrue(flatten([
      for s in data.aws_iam_policy_document.bucket.statement : [
        for c in s.condition : contains(c.values, "arn:aws:cloudtrail:us-east-1:111111111111:trail/org-trail")
        if c.variable == "aws:SourceArn"
      ] if s.sid == "CloudTrailWrite" || s.sid == "CloudTrailAclCheck"
    ]))
    error_message = "CloudTrail's access must be scoped to this trail with aws:SourceArn (confused deputy)."
  }
}

run "forever_retention_has_no_expiration" {
  command = plan

  variables {
    retention_days = 0
  }

  assert {
    condition     = length(aws_s3_bucket_lifecycle_configuration.logs.rule[0].expiration) == 0
    error_message = "retention_days = 0 must keep logs forever."
  }
}

run "retention_shorter_than_archive_is_refused" {
  command = plan

  variables {
    retention_days = 30
  }

  expect_failures = [aws_s3_bucket_lifecycle_configuration.logs]
}
