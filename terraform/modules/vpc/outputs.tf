output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.this.id
}

output "cidr_block" {
  description = "IPv4 CIDR of the VPC."
  value       = aws_vpc.this.cidr_block
}

output "ipv6_cidr_block" {
  description = "Amazon-provided IPv6 /56 of the VPC, or null when IPv6 is off."
  value       = var.ipv6_enabled ? aws_vpc.this.ipv6_cidr_block : null
}

output "azs" {
  description = "Availability zones in use, in subnet order."
  value       = local.azs
}

output "public_subnet_ids" {
  description = "Public subnet IDs, one per AZ. For load balancers."
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "Private subnet IDs, one per AZ. For everything else."
  value       = aws_subnet.private[*].id
}

output "private_route_table_ids" {
  description = "Private route table IDs, one per AZ. Add peering or Transit Gateway routes here."
  value       = aws_route_table.private[*].id
}

output "nat_gateway_count" {
  description = "Number of NAT gateways created by nat_mode."
  value       = local.nat_count
}

output "endpoint_security_group_id" {
  description = "Security group on the interface endpoints, or null when there are none."
  value       = one(aws_security_group.endpoints[*].id)
}

output "estimated_fixed_monthly_cost_usd" {
  description = <<-EOT
    Rough fixed monthly cost of this VPC before data charges, at us-east-1
    list prices: NAT gateways ($32.85 each) and interface endpoints ($7.30
    per endpoint per AZ). Gateway endpoints, the egress-only gateway and
    the VPC itself are free. An estimate for planning, not a bill.
  EOT
  value       = local.nat_count * 32.85 + length(var.interface_endpoints) * var.az_count * 7.30
}
