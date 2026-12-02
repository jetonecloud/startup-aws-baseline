# Run with: cd terraform/modules/organization && terraform test
#
# No AWS credentials needed: the provider is mocked.

mock_provider "aws" {
  mock_resource "aws_organizations_organization" {
    defaults = {
      id                = "o-exampleorg1"
      master_account_id = "111111111111"
      roots = [{
        id           = "r-ab12"
        arn          = "arn:aws:organizations::111111111111:root/o-exampleorg1/r-ab12"
        name         = "Root"
        policy_types = []
      }]
    }
  }

  # Real-looking IDs: the provider validates their format.
  mock_resource "aws_organizations_organizational_unit" {
    defaults = {
      id = "ou-ab12-exmpl123"
    }
  }

  mock_resource "aws_organizations_account" {
    defaults = {
      id = "222222222222"
    }
  }
}

variables {
  accounts = {
    log_archive = { name = "log-archive", email = "aws+log-archive@example.com", ou = "security" }
    prod        = { name = "prod", email = "aws+prod@example.com", ou = "prod" }
  }
}

run "organization_has_all_features_and_scps" {
  command = plan

  assert {
    condition     = aws_organizations_organization.this.feature_set == "ALL"
    error_message = "SCPs need feature_set = ALL; consolidated billing only is not enough."
  }

  assert {
    condition     = contains(aws_organizations_organization.this.enabled_policy_types, "SERVICE_CONTROL_POLICY")
    error_message = "Service control policies must be enabled for the guardrails module."
  }

  assert {
    condition     = contains(aws_organizations_organization.this.aws_service_access_principals, "sso.amazonaws.com")
    error_message = "IAM Identity Center must be trusted at the organization level."
  }

  assert {
    condition     = contains(aws_organizations_organization.this.aws_service_access_principals, "cloudtrail.amazonaws.com")
    error_message = "CloudTrail must be trusted for the organization trail."
  }
}

# Before any apply run on purpose: role_name and iam_user_access_to_billing
# are in ignore_changes, so after an apply OpenTofu plans them from prior
# (mocked) state rather than from configuration.
run "accounts_are_never_closed_by_terraform" {
  command = plan

  assert {
    condition     = alltrue([for a in aws_organizations_account.this : a.close_on_deletion == false])
    error_message = "close_on_deletion must be false: removing a line must not close an AWS account."
  }

  assert {
    condition     = alltrue([for a in aws_organizations_account.this : a.iam_user_access_to_billing == "DENY"])
    error_message = "Billing access for IAM users must default to DENY."
  }

  assert {
    condition     = aws_organizations_account.this["prod"].role_name == "OrganizationAccountAccessRole"
    error_message = "The account access role must keep the AWS default name."
  }
}

run "default_ou_tree_has_two_levels" {
  command = apply

  assert {
    condition     = length(aws_organizations_organizational_unit.top) == 5
    error_message = "Expected five top-level OUs by default."
  }

  assert {
    condition     = length(aws_organizations_organizational_unit.nested) == 2
    error_message = "Expected Prod and NonProd under Workloads."
  }

  assert {
    condition     = aws_organizations_organizational_unit.nested["prod"].parent_id == aws_organizations_organizational_unit.top["workloads"].id
    error_message = "Prod must sit under Workloads."
  }

  assert {
    condition     = aws_organizations_organizational_unit.top["security"].parent_id == "r-ab12"
    error_message = "Top-level OUs must sit under the root."
  }
}

run "rejects_duplicate_emails" {
  command = plan

  variables {
    accounts = {
      a = { name = "a", email = "aws@example.com", ou = "sandbox" }
      b = { name = "b", email = "AWS@example.com", ou = "sandbox" }
    }
  }

  expect_failures = [var.accounts]
}

run "rejects_three_level_tree" {
  command = plan

  variables {
    organizational_units = {
      a = { name = "A" }
      b = { name = "B", parent = "a" }
      c = { name = "C", parent = "b" }
    }
    accounts = {}
  }

  expect_failures = [var.organizational_units]
}
