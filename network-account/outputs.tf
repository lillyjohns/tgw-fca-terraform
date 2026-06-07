output "transit_gateway_id" {
  description = "Transit Gateway ID"
  value       = aws_ec2_transit_gateway.main.id
}

output "transit_gateway_arn" {
  description = "Transit Gateway ARN"
  value       = aws_ec2_transit_gateway.main.arn
}

output "inspection_vpc_id" {
  description = "Inspection VPC ID"
  value       = module.inspection_vpc.vpc_id
}

output "inspection_attachment_id" {
  description = "TGW Attachment ID for Inspection VPC"
  value       = aws_ec2_transit_gateway_vpc_attachment.inspection.id
}

output "spoke_route_table_id" {
  description = "TGW Route Table ID for spoke attachments"
  value       = aws_ec2_transit_gateway_route_table.spoke.id
}

output "inspection_route_table_id" {
  description = "TGW Route Table ID for inspection attachment"
  value       = aws_ec2_transit_gateway_route_table.inspection.id
}

output "firewall_endpoint_ids" {
  description = "Network Firewall endpoint IDs per AZ"
  value       = module.inspection_vpc.firewall_endpoint_ids
}
