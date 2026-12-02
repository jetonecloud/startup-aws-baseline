# Run with: cd terraform/modules/guardrails && terraform test
#
# No AWS credentials needed: the provider is mocked. These tests read the
# rendered policy JSON, because the policy text is the product.

mock_provider "aws" {
  mock_resource "aws_organizations_policy" {
    defaults = {
      id = "p-exmpl123"
    }
  }
}

variables {
  baseline_target_ids  = ["r-ab12"]
  region_target_ids    = ["r-ab12"]
  allowed_regions      = ["us-east-1", "eu-west-1"]
  suspended_target_ids = ["ou-ab12-suspend1"]
}

run "baseline_denies_what_it_says" {
  command = plan

  assert {
    condition = alltrue([
      for sid in ["DenyLeaveOrganization", "DenyRootUser", "ProtectCloudTrail", "ProtectSecurityServices", "ProtectAccountSafetySettings", "ProtectOrganizationAccessRole"] :
      contains([for s in jsondecode(aws_organizations_policy.baseline.content).Statement : s.Sid], sid)
    ])
    error_message = "The baseline SCP is missing a guardrail statement."
  }

  assert {
    condition     = alltrue([for s in jsondecode(aws_organizations_policy.baseline.content).Statement : s.Effect == "Deny"])
    error_message = "Every statement in an SCP guardrail must be a Deny."
  }

  assert {
    condition     = aws_organizations_policy.baseline.type == "SERVICE_CONTROL_POLICY"
    error_message = "The baseline must be a service control policy."
  }
}

run "root_user_statement_has_no_exemption" {
  command = plan

  assert {
    condition = jsonencode(keys([
      for s in jsondecode(aws_organizations_policy.baseline.content).Statement :
      s.Condition if s.Sid == "DenyRootUser"
    ][0])) == jsonencode(["StringLike"])
    error_message = "Nothing may be exempt from the root-user deny."
  }
}

run "policies_fit_the_aws_size_limit" {
  command = plan

  variables {
    deny_iam_user_access_keys = true
    require_imdsv2            = true
  }

  assert {
    condition     = length(aws_organizations_policy.baseline.content) <= 5120
    error_message = "The baseline SCP with every option on exceeds AWS's 5,120 character limit."
  }

  assert {
    condition     = length(aws_organizations_policy.regions[0].content) <= 5120
    error_message = "The region SCP exceeds AWS's 5,120 character limit."
  }
}

run "optional_guardrails_are_off_by_default" {
  command = plan

  assert {
    condition     = !strcontains(aws_organizations_policy.baseline.content, "iam:CreateAccessKey")
    error_message = "Denying access keys must be opt-in."
  }

  assert {
    condition     = !strcontains(aws_organizations_policy.baseline.content, "MetadataHttpTokens")
    error_message = "Requiring IMDSv2 must be opt-in."
  }
}

run "region_policy_uses_allowed_regions_and_exempts_global_services" {
  command = plan

  assert {
    condition = (
      jsonencode(jsondecode(aws_organizations_policy.regions[0].content).Statement[0].Condition.StringNotEquals["aws:RequestedRegion"])
      == jsonencode(["us-east-1", "eu-west-1"])
    )
    error_message = "The region SCP must deny everything outside allowed_regions."
  }

  assert {
    condition = alltrue([
      for a in ["iam:*", "sts:*", "sso:*", "organizations:*", "support:*"] :
      contains(jsondecode(aws_organizations_policy.regions[0].content).Statement[0].NotAction, a)
    ])
    error_message = "Global services must be exempt from the region restriction, or sign-in and IAM break."
  }
}

run "no_region_policy_when_no_targets" {
  command = plan

  variables {
    region_target_ids = []
    allowed_regions   = []
  }

  assert {
    condition     = length(aws_organizations_policy.regions) == 0
    error_message = "No region SCP should exist when it is attached nowhere."
  }
}

run "region_policy_without_regions_is_refused" {
  command = plan

  variables {
    allowed_regions = []
  }

  expect_failures = [aws_organizations_policy.regions]
}

run "suspended_ou_gets_deny_all" {
  command = plan

  assert {
    condition     = jsondecode(aws_organizations_policy.deny_all[0].content).Statement[0].Action == "*"
    error_message = "Suspended accounts must be denied everything."
  }

  assert {
    condition     = aws_organizations_policy_attachment.deny_all["ou-ab12-suspend1"].target_id == "ou-ab12-suspend1"
    error_message = "The deny-all SCP must be attached to the suspended OU."
  }
}

run "empty_exempt_list_renders_valid_policy" {
  command = plan

  variables {
    exempt_principal_arns = []
  }

  assert {
    condition = alltrue([
      for s in jsondecode(aws_organizations_policy.baseline.content).Statement :
      try(s.Condition, null) != {}
    ])
    error_message = "AWS rejects an empty Condition block."
  }
}
