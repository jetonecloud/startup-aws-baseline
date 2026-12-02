# Run with: cd terraform/modules/identity-center && terraform test
#
# No AWS credentials needed: the provider is mocked.

mock_provider "aws" {
  mock_data "aws_ssoadmin_instances" {
    defaults = {
      arns               = ["arn:aws:sso:::instance/ssoins-1111111111111111"]
      identity_store_ids = ["d-1111111111"]
    }
  }

  mock_data "aws_identitystore_group" {
    defaults = {
      group_id = "99999999-9999-9999-9999-999999999999"
    }
  }

  mock_resource "aws_ssoadmin_permission_set" {
    defaults = {
      arn = "arn:aws:sso:::permissionSet/ssoins-1111111111111111/ps-1111111111111111"
    }
  }

  mock_resource "aws_identitystore_group" {
    defaults = {
      group_id = "11111111-1111-1111-1111-111111111111"
    }
  }
}

variables {
  account_ids = {
    prod    = "222222222222"
    staging = "333333333333"
  }

  assignments = [
    { group = "aws-admins", permission_set = "AdministratorAccess", accounts = ["prod", "staging"] },
    { group = "aws-engineers", permission_set = "PowerUserAccess", accounts = ["staging"] },
    { group = "aws-engineers", permission_set = "ReadOnlyAccess", accounts = ["prod"] },
  ]
}

run "assignments_fan_out_per_account" {
  command = apply

  assert {
    condition     = length(aws_ssoadmin_account_assignment.this) == 4
    error_message = "Expected one assignment per (group, permission set, account)."
  }

  assert {
    condition     = alltrue([for a in aws_ssoadmin_account_assignment.this : a.principal_type == "GROUP"])
    error_message = "Access is granted to groups only, never to individual users."
  }

  assert {
    condition     = aws_ssoadmin_account_assignment.this["aws-engineers|ReadOnlyAccess|prod"].target_id == "222222222222"
    error_message = "Account keys must resolve through account_ids."
  }
}

run "admin_sessions_are_shortest" {
  command = plan

  assert {
    condition     = aws_ssoadmin_permission_set.this["AdministratorAccess"].session_duration == "PT1H"
    error_message = "Admin sessions should last one hour."
  }

  assert {
    condition     = aws_ssoadmin_managed_policy_attachment.this["Billing|arn:aws:iam::aws:policy/job-function/Billing"].managed_policy_arn == "arn:aws:iam::aws:policy/job-function/Billing"
    error_message = "The Billing permission set must use the AWS Billing job-function policy."
  }
}

run "synced_groups_are_looked_up_not_created" {
  command = plan

  variables {
    groups = {
      "aws-admins"    = { existing = true }
      "aws-engineers" = {}
    }
    assignments = [
      { group = "aws-admins", permission_set = "AdministratorAccess", accounts = ["prod"] },
    ]
  }

  assert {
    condition     = length(aws_identitystore_group.this) == 1 && contains(keys(aws_identitystore_group.this), "aws-engineers")
    error_message = "Only groups without existing = true are created."
  }

  assert {
    condition     = length(data.aws_identitystore_group.existing) == 1
    error_message = "Existing (SCIM-synced) groups are looked up."
  }
}

run "unknown_account_key_is_refused" {
  command = plan

  variables {
    assignments = [
      { group = "aws-admins", permission_set = "AdministratorAccess", accounts = ["typo"] },
    ]
  }

  expect_failures = [aws_ssoadmin_account_assignment.this]
}

run "session_duration_is_validated" {
  command = plan

  variables {
    permission_sets = {
      Broken = { description = "x", session_duration = "PT24H" }
    }
    assignments = []
  }

  expect_failures = [var.permission_sets]
}
