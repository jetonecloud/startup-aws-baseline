terraform {
  # 1.7.0 for mock_provider in terraform test. Also satisfied by OpenTofu
  # 1.7+, which this module is tested against.
  required_version = ">= 1.7.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0, < 7.0.0"
      # aws             = the management account (where the trail must live)
      # aws.log_archive = the log archive account (where the logs land)
      configuration_aliases = [aws.log_archive]
    }
  }
}
