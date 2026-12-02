# Run with: cd terraform/modules/vpc && terraform test
#
# No AWS credentials needed: the provider is mocked.

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c", "us-east-1d"]
    }
  }
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
  mock_resource "aws_vpc" {
    defaults = {
      id              = "vpc-0123456789abcdef0"
      ipv6_cidr_block = "2600:1f18:1234:5600::/56"
    }
  }
  mock_resource "aws_cloudwatch_log_group" {
    defaults = { arn = "arn:aws:logs:us-east-1:222222222222:log-group:/vpc/test/flow-logs" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::222222222222:role/test-flow-logs" }
  }
}

variables {
  name = "test"
}

run "default_has_no_nat_and_costs_nothing" {
  command = plan

  assert {
    condition     = length(aws_nat_gateway.this) == 0 && length(aws_eip.nat) == 0
    error_message = "The default must create no NAT gateway and no Elastic IP."
  }

  assert {
    condition     = length(aws_route.private_nat) == 0
    error_message = "Without NAT there must be no IPv4 default route in private subnets."
  }

  assert {
    condition     = output.estimated_fixed_monthly_cost_usd == 0
    error_message = "The default VPC must have no fixed monthly cost."
  }
}

run "private_subnets_get_free_egress" {
  command = apply

  assert {
    condition     = length(aws_egress_only_internet_gateway.this) == 1
    error_message = "IPv6 egress needs an egress-only internet gateway."
  }

  assert {
    condition     = length(aws_route.private_ipv6) == 2 && alltrue([for r in aws_route.private_ipv6 : r.destination_ipv6_cidr_block == "::/0"])
    error_message = "Every private route table needs ::/0 through the egress-only gateway."
  }

  assert {
    condition     = toset(keys(aws_vpc_endpoint.gateway)) == toset(["s3", "dynamodb"])
    error_message = "S3 and DynamoDB gateway endpoints are free and must always exist."
  }

  assert {
    condition     = aws_vpc_endpoint.gateway["s3"].service_name == "com.amazonaws.us-east-1.s3"
    error_message = "Gateway endpoint service names must use the current region."
  }

  assert {
    condition     = aws_subnet.private[1].ipv6_cidr_block == "2600:1f18:1234:5681::/64"
    error_message = "Private subnets take IPv6 /64s from the upper half of the /56."
  }
}

run "nothing_gets_a_public_ip_by_default" {
  command = plan

  assert {
    condition     = alltrue(concat([for s in aws_subnet.public : !s.map_public_ip_on_launch], [for s in aws_subnet.private : !s.map_public_ip_on_launch]))
    error_message = "No subnet may hand out public IPv4 addresses automatically."
  }

  assert {
    condition     = length(aws_default_security_group.this.ingress) == 0 && length(aws_default_security_group.this.egress) == 0
    error_message = "The default security group must have no rules."
  }
}

run "subnets_do_not_overlap" {
  command = plan

  variables {
    az_count = 4
  }

  assert {
    condition = length(distinct(concat(
      [for s in aws_subnet.public : s.cidr_block],
      [for s in aws_subnet.private : s.cidr_block],
    ))) == 8
    error_message = "Public and private subnet ranges must not overlap."
  }
}

run "single_nat_is_shared" {
  command = plan

  variables {
    nat_mode = "single"
    az_count = 3
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 1 && length(aws_route.private_nat) == 3
    error_message = "single mode: one NAT gateway, routed from every private route table."
  }

  assert {
    condition     = output.estimated_fixed_monthly_cost_usd == 32.85
    error_message = "single mode should estimate one NAT gateway."
  }
}

run "per_az_nat" {
  command = plan

  variables {
    nat_mode = "per_az"
    az_count = 3
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 3
    error_message = "per_az mode: one NAT gateway per AZ."
  }
}

run "interface_endpoints_are_private_and_priced" {
  command = plan

  variables {
    interface_endpoints = ["ecr.api", "ecr.dkr", "logs"]
  }

  assert {
    condition     = alltrue([for e in aws_vpc_endpoint.interface : e.private_dns_enabled])
    error_message = "Interface endpoints need private DNS, or SDKs will not use them."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.endpoints_ipv4[0].cidr_ipv4 == "10.0.0.0/16"
    error_message = "Endpoints accept HTTPS from the VPC only."
  }

  assert {
    condition     = output.estimated_fixed_monthly_cost_usd == 3 * 2 * 7.30
    error_message = "Cost estimate must count each endpoint in each AZ."
  }
}

run "flow_logs_on_by_default" {
  command = plan

  assert {
    condition     = length(aws_flow_log.this) == 1 && aws_flow_log.this[0].traffic_type == "REJECT"
    error_message = "Flow logs of rejected traffic must be on by default."
  }

  assert {
    condition     = aws_cloudwatch_log_group.flow_logs[0].retention_in_days == 30
    error_message = "Flow logs must not be kept forever by default."
  }
}

run "ipv4_only_still_works" {
  command = plan

  variables {
    ipv6_enabled = false
  }

  assert {
    condition     = length(aws_egress_only_internet_gateway.this) == 0 && length(aws_route.private_ipv6) == 0
    error_message = "No IPv6 routing when IPv6 is off."
  }
}

run "rejects_bad_nat_mode" {
  command = plan

  variables {
    nat_mode = "two"
  }

  expect_failures = [var.nat_mode]
}
