output "vpc_id" {
  description = "Spoke VPC ID"
  value       = aws_vpc.spoke.id
}

output "tgw_attachment_id" {
  description = "Transit Gateway VPC attachment ID"
  value       = aws_ec2_transit_gateway_vpc_attachment.spoke.id
}

output "workload_subnet_ids" {
  description = "Workload subnet IDs"
  value       = aws_subnet.workload[*].id
}

output "instance_id" {
  description = "EC2 test instance ID"
  value       = aws_instance.workload.id
}

output "instance_private_ip" {
  description = "EC2 test instance private IP"
  value       = aws_instance.workload.private_ip
}
