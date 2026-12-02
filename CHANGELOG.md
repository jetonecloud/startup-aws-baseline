# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project follows [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-12-02

Initial release.

### Added

- `organization` module: the organization with SCPs and tag policies
  enabled, a two-level OU tree (Security, Infrastructure, Workloads/Prod,
  Workloads/NonProd, Sandbox, Suspended) and member accounts.
  `close_on_deletion` is hard-coded to `false`.
- `guardrails` module: a baseline SCP denying root user use, leaving the
  organization, stopping CloudTrail, GuardDuty, Config, Security Hub and
  Access Analyzer, disabling default EBS encryption or the account S3
  public access block, and tampering with `OrganizationAccountAccessRole`.
  An optional region fence with global services exempt, a deny-all for
  the Suspended OU, and opt-in denies for IAM users/access keys and
  IMDSv1.
- `identity-center` module: permission sets (AdministratorAccess 1h,
  PowerUserAccess 4h, ReadOnlyAccess 8h, Billing 4h), groups created or
  looked up from a SCIM-synced directory, and group-only assignments
  keyed by account name.
- `org-cloudtrail` module: a multi-region organization trail with log
  file validation, delivered to a bucket in the log archive account with
  versioning, SSE-KMS and a Bucket Key, public access blocked, ACLs
  disabled, TLS required, object deletion denied to every principal, and
  CloudTrail scoped by `aws:SourceArn`.
- `vpc` module: dual-stack VPC with no NAT gateway by default, S3 and
  DynamoDB gateway endpoints, an egress-only internet gateway, opt-in
  interface endpoints and NAT (`single` or `per_az`), REJECT flow logs,
  a locked-down default security group, and an estimated fixed monthly
  cost output.
- `management-account` and `workload-vpc` examples.
- `terraform test` suites for every module, run with Terraform and
  OpenTofu in CI with no AWS credentials, plus tflint, yamllint, Trivy
  and Checkov.
