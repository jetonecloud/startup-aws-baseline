output "vpc_id" {
  description = "ID of the VPC."
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "Public subnets, for load balancers."
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Private subnets, for everything else."
  value       = module.vpc.private_subnet_ids
}

output "estimated_fixed_monthly_cost_usd" {
  description = "Fixed monthly cost of this VPC before data charges (us-east-1 list prices)."
  value       = module.vpc.estimated_fixed_monthly_cost_usd
}
