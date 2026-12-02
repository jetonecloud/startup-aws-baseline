# Service control policies.
#
# SCPs only ever restrict; they never grant. Every statement below is a
# Deny with Resource "*", which is what a guardrail is: "nobody in these
# accounts may do X". That is why the scanners' wildcard-resource findings
# are suppressed for this module (see .trivyignore).
#
# AWS limits: 5,120 characters per SCP and 5 SCPs per target, including the
# default FullAWSAccess. This module uses at most two per target (baseline
# + regions), and terraform test asserts the size limit.

locals {
  # Exemption condition for the "protect" statements, or null when the
  # caller emptied the list. merge() skips null arguments, which is how a
  # statement ends up with no Condition key at all: AWS rejects an empty
  # "Condition": {}.
  exempt = length(var.exempt_principal_arns) > 0 ? {
    ArnNotLike = { "aws:PrincipalARN" = var.exempt_principal_arns }
  } : null

  exempt_block = local.exempt == null ? null : { Condition = local.exempt }

  baseline_statements = concat(
    [
      {
        # Leaving the organization would remove the account from every
        # guardrail in one API call.
        Sid      = "DenyLeaveOrganization"
        Effect   = "Deny"
        Action   = ["organizations:LeaveOrganization"]
        Resource = "*"
      },
      {
        # The root user of a member account should never be used. AWS
        # recommends exactly this SCP:
        # https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_scps_examples_general.html
        Sid       = "DenyRootUser"
        Effect    = "Deny"
        Action    = "*"
        Resource  = "*"
        Condition = { StringLike = { "aws:PrincipalArn" = ["arn:aws:iam::*:root"] } }
      },
      merge({
        # The organization trail lives in the management account and
        # cannot be changed from a member account anyway; this covers
        # account-level trails someone adds later.
        Sid    = "ProtectCloudTrail"
        Effect = "Deny"
        Action = [
          "cloudtrail:DeleteTrail",
          "cloudtrail:PutEventSelectors",
          "cloudtrail:StopLogging",
          "cloudtrail:UpdateTrail",
        ]
        Resource = "*"
      }, local.exempt_block),
      merge({
        # The security services an attacker turns off first.
        Sid    = "ProtectSecurityServices"
        Effect = "Deny"
        Action = [
          "access-analyzer:DeleteAnalyzer",
          "config:DeleteConfigurationRecorder",
          "config:DeleteDeliveryChannel",
          "config:StopConfigurationRecorder",
          "guardduty:DeleteDetector",
          "guardduty:DisassociateFromMasterAccount",
          "guardduty:DisassociateFromAdministratorAccount",
          "guardduty:UpdateDetector",
          "securityhub:DisableSecurityHub",
        ]
        Resource = "*"
      }, local.exempt_block),
      merge({
        # Account-wide safety settings: default EBS encryption and the
        # account-level S3 public access block.
        Sid    = "ProtectAccountSafetySettings"
        Effect = "Deny"
        Action = [
          "ec2:DisableEbsEncryptionByDefault",
          "s3:PutAccountPublicAccessBlock",
        ]
        Resource = "*"
      }, local.exempt_block),
      merge({
        # The role the management account uses to reach member accounts.
        # If someone in a member account can change its trust policy, they
        # can lock the organization out.
        Sid    = "ProtectOrganizationAccessRole"
        Effect = "Deny"
        Action = [
          "iam:AttachRolePolicy",
          "iam:DeleteRole",
          "iam:DeleteRolePermissionsBoundary",
          "iam:DeleteRolePolicy",
          "iam:DetachRolePolicy",
          "iam:PutRolePermissionsBoundary",
          "iam:PutRolePolicy",
          "iam:UpdateAssumeRolePolicy",
          "iam:UpdateRole",
        ]
        Resource = "arn:aws:iam::*:role/OrganizationAccountAccessRole"
      }, local.exempt_block),
    ],
    # Optional statements: a filtered for expression rather than
    # `cond ? [..] : []`, because HCL cannot unify tuples of different
    # lengths in a conditional.
    [for s in [
      merge({
        Sid      = "DenyIamUsersAndAccessKeys"
        Effect   = "Deny"
        Action   = ["iam:CreateUser", "iam:CreateAccessKey"]
        Resource = "*"
      }, local.exempt_block),
    ] : s if var.deny_iam_user_access_keys],
    [for s in [
      {
        # https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/configuring-IMDS-new-instances.html
        Sid       = "RequireImdsV2"
        Effect    = "Deny"
        Action    = "ec2:RunInstances"
        Resource  = "arn:aws:ec2:*:*:instance/*"
        Condition = { StringNotEquals = { "ec2:MetadataHttpTokens" = "required" } }
      },
      {
        Sid       = "DenyImdsV1Downgrade"
        Effect    = "Deny"
        Action    = "ec2:ModifyInstanceMetadataOptions"
        Resource  = "*"
        Condition = merge(local.exempt, { StringNotEquals = { "ec2:Attribute/HttpTokens" = "required" } })
      },
    ] : s if var.require_imdsv2],
  )

  # Global services that must keep working whatever region is allowed.
  # Based on AWS's documented example, plus Identity Center, account and
  # billing actions that are served from us-east-1:
  # https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_scps_examples_general.html#example-scp-deny-region
  global_actions = [
    "a4b:*", "access-analyzer:*", "account:*", "acm:*", "aws-marketplace-management:*",
    "aws-marketplace:*", "aws-portal:*", "billing:*", "budgets:*", "ce:*", "chime:*",
    "cloudfront:*", "config:*", "cur:*", "directconnect:*", "ec2:DescribeRegions",
    "ec2:DescribeTransitGateways", "ec2:DescribeVpnGateways", "fms:*", "freetier:*",
    "globalaccelerator:*", "health:*", "iam:*", "identitystore:*", "importexport:*",
    "invoicing:*", "kms:*", "networkmanager:*", "organizations:*", "payments:*",
    "pricing:*", "route53-recovery-cluster:*", "route53-recovery-control-config:*",
    "route53-recovery-readiness:*", "route53:*", "route53domains:*",
    "s3:GetAccountPublic*", "s3:ListAllMyBuckets", "s3:ListMultiRegionAccessPoints",
    "s3:PutAccountPublic*", "shield:*", "sso:*", "sts:*", "support:*", "tax:*",
    "trustedadvisor:*", "waf-regional:*", "waf:*", "wafv2:*", "wellarchitected:*",
  ]

  region_policy = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyOutsideAllowedRegions"
        Effect    = "Deny"
        NotAction = local.global_actions
        Resource  = "*"
        Condition = merge(local.exempt, {
          StringNotEquals = { "aws:RequestedRegion" = var.allowed_regions }
        })
      },
    ]
  }

  baseline_policy = {
    Version   = "2012-10-17"
    Statement = local.baseline_statements
  }

  deny_all_policy = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "DenyEverything"
        Effect   = "Deny"
        Action   = "*"
        Resource = "*"
      },
    ]
  }
}
