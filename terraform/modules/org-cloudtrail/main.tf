# Organization CloudTrail: one multi-region trail in the management
# account that records management events for every account in the
# organization, delivered to an encrypted, versioned bucket in the log
# archive account that people in the workload accounts cannot reach.
#
# Management events from the first copy of a trail are free. Data events
# (S3 object reads, Lambda invokes) are not and are not enabled here.

data "aws_caller_identity" "management" {}

data "aws_caller_identity" "log_archive" {
  provider = aws.log_archive
}

data "aws_region" "current" {}

data "aws_partition" "current" {}

locals {
  partition      = data.aws_partition.current.partition
  region         = data.aws_region.current.region
  management_id  = data.aws_caller_identity.management.account_id
  log_archive_id = data.aws_caller_identity.log_archive.account_id

  bucket_name = coalesce(var.bucket_name, "${var.name}-${local.log_archive_id}-${local.region}")

  # Built from parts rather than read from the resource: the bucket policy
  # and key policy need the trail ARN, and the trail needs both of them to
  # exist first.
  trail_arn = "arn:${local.partition}:cloudtrail:${local.region}:${local.management_id}:trail/${var.name}"
}

# ---------------------------------------------------------------------
# Log archive account: key and bucket
# ---------------------------------------------------------------------

resource "aws_kms_key" "logs" {
  provider = aws.log_archive

  description             = "Encrypts the organization CloudTrail logs."
  enable_key_rotation     = true
  deletion_window_in_days = var.kms_deletion_window_days
  policy                  = data.aws_iam_policy_document.key.json
  tags                    = var.tags
}

resource "aws_kms_alias" "logs" {
  provider = aws.log_archive

  name          = "alias/${var.name}"
  target_key_id = aws_kms_key.logs.key_id
}

# Key policy, following AWS's documented CloudTrail key policy:
# https://docs.aws.amazon.com/awscloudtrail/latest/userguide/create-kms-key-policy-for-cloudtrail.html
# In a key policy "Resource": "*" means "this key".
data "aws_iam_policy_document" "key" {
  statement {
    sid       = "LogArchiveAccountAdministers"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:${local.partition}:iam::${local.log_archive_id}:root"]
    }
  }

  statement {
    sid       = "CloudTrailEncryptsLogs"
    actions   = ["kms:GenerateDataKey*"]
    resources = ["*"]

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }

    condition {
      test     = "StringLike"
      variable = "kms:EncryptionContext:aws:cloudtrail:arn"
      values   = ["arn:${local.partition}:cloudtrail:*:${local.management_id}:trail/*"]
    }
  }

  statement {
    sid       = "CloudTrailDescribesKey"
    actions   = ["kms:DescribeKey"]
    resources = ["*"]

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }
}

resource "aws_s3_bucket" "logs" {
  provider = aws.log_archive

  bucket = local.bucket_name
  # Never delete audit logs as a side effect of terraform destroy.
  force_destroy = false
  tags          = var.tags
}

resource "aws_s3_bucket_ownership_controls" "logs" {
  provider = aws.log_archive

  bucket = aws_s3_bucket.logs.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "logs" {
  provider = aws.log_archive

  bucket                  = aws_s3_bucket.logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "logs" {
  provider = aws.log_archive

  bucket = aws_s3_bucket.logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  provider = aws.log_archive

  bucket = aws_s3_bucket.logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.logs.arn
    }
    # S3 Bucket Keys cut KMS request costs by up to 99% for a bucket that
    # receives a constant stream of small objects, which is exactly this.
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "logs" {
  provider = aws.log_archive

  bucket = aws_s3_bucket.logs.id

  rule {
    id     = "archive-and-expire"
    status = "Enabled"

    filter {}

    transition {
      days          = var.glacier_transition_days
      storage_class = "GLACIER_IR"
    }

    dynamic "expiration" {
      for_each = var.retention_days > 0 ? [1] : []
      content {
        days = var.retention_days
      }
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  depends_on = [aws_s3_bucket_versioning.logs]

  lifecycle {
    # A precondition rather than a variable validation: validations that
    # refer to another variable need Terraform/OpenTofu 1.9, and this
    # module supports 1.7.
    precondition {
      condition     = var.retention_days == 0 || var.retention_days > var.glacier_transition_days
      error_message = "retention_days must be 0 (forever) or longer than glacier_transition_days."
    }
  }
}

# Bucket policy, following AWS's documented organization trail policy:
# https://docs.aws.amazon.com/awscloudtrail/latest/userguide/create-s3-bucket-policy-for-cloudtrail.html
data "aws_iam_policy_document" "bucket" {
  statement {
    sid       = "CloudTrailAclCheck"
    actions   = ["s3:GetBucketAcl"]
    resources = [aws_s3_bucket.logs.arn]

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }

  statement {
    sid     = "CloudTrailWrite"
    actions = ["s3:PutObject"]
    resources = [
      "${aws_s3_bucket.logs.arn}/AWSLogs/${local.management_id}/*",
      "${aws_s3_bucket.logs.arn}/AWSLogs/${var.organization_id}/*",
    ]

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }

  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.logs.arn, "${aws_s3_bucket.logs.arn}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }

  statement {
    # Nobody deletes a log object by hand, admins included. The lifecycle
    # rule still expires objects: lifecycle actions are not API calls a
    # bucket policy can deny.
    sid       = "DenyLogDeletion"
    effect    = "Deny"
    actions   = ["s3:DeleteObject", "s3:DeleteObjectVersion"]
    resources = ["${aws_s3_bucket.logs.arn}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }
}

resource "aws_s3_bucket_policy" "logs" {
  provider = aws.log_archive

  bucket = aws_s3_bucket.logs.id
  policy = data.aws_iam_policy_document.bucket.json

  depends_on = [aws_s3_bucket_public_access_block.logs]
}

# ---------------------------------------------------------------------
# Management account: the trail
# ---------------------------------------------------------------------

resource "aws_cloudtrail" "this" {
  # checkov:skip=CKV_AWS_252:An SNS message per delivered log file is noise for an org trail; alert on events with EventBridge instead.
  name           = var.name
  s3_bucket_name = aws_s3_bucket.logs.id
  kms_key_id     = aws_kms_key.logs.arn

  is_organization_trail         = true
  is_multi_region_trail         = true
  include_global_service_events = true
  enable_log_file_validation    = true

  tags = var.tags

  depends_on = [
    aws_s3_bucket_policy.logs,
    aws_s3_bucket_server_side_encryption_configuration.logs,
  ]
}
