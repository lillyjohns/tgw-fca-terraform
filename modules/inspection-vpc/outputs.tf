output "vpc_id" {
  description = "Inspection VPC ID"
  value       = aws_vpc.inspection.id
}

output "tgw_subnet_ids" {
  description = "TGW attachment subnet IDs"
  value       = aws_subnet.tgw[*].id
}

output "tgw_route_table_ids" {
  description = "Route table IDs for TGW subnets"
  value       = aws_route_table.tgw[*].id
}

output "nfw_route_table_ids" {
  description = "Route table IDs for firewall subnets"
  value       = aws_route_table.firewall[*].id
}

output "public_route_table_ids" {
  description = "Route table IDs for public subnets"
  value       = aws_route_table.public[*].id
}

output "firewall_endpoint_ids" {
  description = "Network Firewall VPC endpoint IDs per AZ"
  value       = local.firewall_endpoint_ids
}

output "nat_gateway_ids" {
  description = "NAT Gateway IDs per AZ"
  value       = aws_nat_gateway.inspection[*].id
}

output "firewall_policy_arn" {
  description = "Network Firewall Policy ARN"
  value       = aws_networkfirewall_firewall_policy.inspection.arn
}
