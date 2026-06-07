output "prod_vpc_id" {
  description = "Production VPC ID"
  value       = module.prod_vpc.vpc_id
}

output "dev_vpc_id" {
  description = "Development VPC ID"
  value       = module.dev_vpc.vpc_id
}

output "prod_tgw_attachment_id" {
  description = "Prod TGW attachment ID"
  value       = module.prod_vpc.tgw_attachment_id
}

output "dev_tgw_attachment_id" {
  description = "Dev TGW attachment ID"
  value       = module.dev_vpc.tgw_attachment_id
}

output "prod_instance_id" {
  description = "Prod EC2 instance ID (for SSM testing)"
  value       = module.prod_vpc.instance_id
}

output "dev_instance_id" {
  description = "Dev EC2 instance ID (for SSM testing)"
  value       = module.dev_vpc.instance_id
}

output "prod_instance_ip" {
  description = "Prod EC2 instance private IP"
  value       = module.prod_vpc.instance_private_ip
}

output "dev_instance_ip" {
  description = "Dev EC2 instance private IP"
  value       = module.dev_vpc.instance_private_ip
}
