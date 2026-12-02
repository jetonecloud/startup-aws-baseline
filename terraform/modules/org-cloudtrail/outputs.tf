output "trail_arn" {
  description = "ARN of the organization trail."
  value       = aws_cloudtrail.this.arn
}

output "bucket_name" {
  description = "Name of the log bucket in the log archive account."
  value       = aws_s3_bucket.logs.id
}

output "bucket_arn" {
  description = "ARN of the log bucket. Point Athena or your SIEM here."
  value       = aws_s3_bucket.logs.arn
}

output "kms_key_arn" {
  description = "ARN of the KMS key that encrypts the logs. Anyone reading the logs needs kms:Decrypt on it."
  value       = aws_kms_key.logs.arn
}
