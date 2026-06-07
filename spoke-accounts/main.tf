# --- spoke-accounts/main.tf ---
# Deploy Prod and Dev spoke VPCs, attach to TGW, configure routing

# ---------- DATA SOURCES ----------
# Get TGW from network account (shared via RAM)
data "aws_ec2_transit_gateway" "shared" {
  provider = aws.prod

  filter {
    name   = "state"
    values = ["available"]
  }

  filter {
    name   = "tag:Name"
    values = ["tgw-${var.identifier}"]
  }
}

# ---------- PROD SPOKE VPC ----------
module "prod_vpc" {
  source = "../modules/spoke-vpc"

  providers = {
    aws = aws.prod
  }

  identifier         = var.identifier
  vpc_name           = "prod"
  vpc_cidr           = var.prod_vpc_cidr
  availability_zones = var.availability_zones
  transit_gateway_id = data.aws_ec2_transit_gateway.shared.id
  aws_region         = var.aws_region
}

# ---------- DEV SPOKE VPC ----------
module "dev_vpc" {
  source = "../modules/spoke-vpc"

  providers = {
    aws = aws.dev
  }

  identifier         = var.identifier
  vpc_name           = "dev"
  vpc_cidr           = var.dev_vpc_cidr
  availability_zones = var.availability_zones
  transit_gateway_id = data.aws_ec2_transit_gateway.shared.id
  aws_region         = var.aws_region
}

# ---------- TGW ROUTING (Network Account) ----------
# Associate spoke attachments with spoke route table
resource "aws_ec2_transit_gateway_route_table_association" "prod" {
  provider = aws.network

  transit_gateway_attachment_id  = module.prod_vpc.tgw_attachment_id
  transit_gateway_route_table_id = var.spoke_route_table_id
}

resource "aws_ec2_transit_gateway_route_table_association" "dev" {
  provider = aws.network

  transit_gateway_attachment_id  = module.dev_vpc.tgw_attachment_id
  transit_gateway_route_table_id = var.spoke_route_table_id
}

# Propagate spoke routes to inspection route table (for return traffic)
resource "aws_ec2_transit_gateway_route_table_propagation" "prod_to_inspection" {
  provider = aws.network

  transit_gateway_attachment_id  = module.prod_vpc.tgw_attachment_id
  transit_gateway_route_table_id = var.inspection_route_table_id
}

resource "aws_ec2_transit_gateway_route_table_propagation" "dev_to_inspection" {
  provider = aws.network

  transit_gateway_attachment_id  = module.dev_vpc.tgw_attachment_id
  transit_gateway_route_table_id = var.inspection_route_table_id
}

# Propagate spoke routes to spoke route table (for east-west via inspection)
resource "aws_ec2_transit_gateway_route_table_propagation" "prod_to_spoke" {
  provider = aws.network

  transit_gateway_attachment_id  = module.prod_vpc.tgw_attachment_id
  transit_gateway_route_table_id = var.spoke_route_table_id
}

resource "aws_ec2_transit_gateway_route_table_propagation" "dev_to_spoke" {
  provider = aws.network

  transit_gateway_attachment_id  = module.dev_vpc.tgw_attachment_id
  transit_gateway_route_table_id = var.spoke_route_table_id
}
