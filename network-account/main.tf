# --- network-account/main.tf ---
# Transit Gateway, Inspection VPC with AWS Network Firewall, NAT Gateways

data "aws_caller_identity" "network" {}
data "aws_organizations_organization" "org" {}

# ---------- TRANSIT GATEWAY ----------
resource "aws_ec2_transit_gateway" "main" {
  description                     = "Transit Gateway - ${var.identifier}"
  amazon_side_asn                 = 65050
  auto_accept_shared_attachments  = "enable"
  default_route_table_association = "disable"
  default_route_table_propagation = "disable"
  dns_support                     = "enable"
  vpn_ecmp_support                = "enable"

  tags = {
    Name = "tgw-${var.identifier}"
  }
}

# TGW Route Tables
resource "aws_ec2_transit_gateway_route_table" "inspection" {
  transit_gateway_id = aws_ec2_transit_gateway.main.id

  tags = {
    Name = "tgw-rtb-inspection-${var.identifier}"
  }
}

resource "aws_ec2_transit_gateway_route_table" "spoke" {
  transit_gateway_id = aws_ec2_transit_gateway.main.id

  tags = {
    Name = "tgw-rtb-spoke-${var.identifier}"
  }
}

# ---------- INSPECTION VPC ----------
module "inspection_vpc" {
  source = "../modules/inspection-vpc"

  identifier         = var.identifier
  vpc_cidr           = var.inspection_vpc_cidr
  availability_zones = var.availability_zones
  transit_gateway_id = aws_ec2_transit_gateway.main.id
}

# TGW Attachment for Inspection VPC
resource "aws_ec2_transit_gateway_vpc_attachment" "inspection" {
  subnet_ids                                      = module.inspection_vpc.tgw_subnet_ids
  transit_gateway_id                              = aws_ec2_transit_gateway.main.id
  vpc_id                                          = module.inspection_vpc.vpc_id
  appliance_mode_support                          = "enable"
  transit_gateway_default_route_table_association = false
  transit_gateway_default_route_table_propagation = false

  tags = {
    Name = "tgw-attach-inspection-${var.identifier}"
  }
}

# Associate inspection attachment with inspection route table
resource "aws_ec2_transit_gateway_route_table_association" "inspection" {
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.inspection.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.inspection.id
}

# Spoke route table: default route to inspection
resource "aws_ec2_transit_gateway_route" "spoke_default" {
  destination_cidr_block         = "0.0.0.0/0"
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.inspection.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.spoke.id
}

# Inspection route table: routes back to spokes (added after spoke attachments)
# These are created in spoke-accounts and propagated

# ---------- RAM SHARE (TGW to Organization) ----------
resource "aws_ram_resource_share" "tgw_share" {
  name                      = "TGW Resource Share - ${var.identifier}"
  allow_external_principals = false

  tags = {
    Name = "ram-tgw-${var.identifier}"
  }
}

resource "aws_ram_principal_association" "org" {
  principal          = data.aws_organizations_organization.org.arn
  resource_share_arn = aws_ram_resource_share.tgw_share.arn
}

resource "aws_ram_resource_association" "tgw" {
  resource_arn       = aws_ec2_transit_gateway.main.arn
  resource_share_arn = aws_ram_resource_share.tgw_share.arn
}

# ---------- INSPECTION VPC ROUTING ----------
# TGW subnet routes: 0.0.0.0/0 → NFW endpoints
resource "aws_route" "tgw_to_nfw" {
  count = length(var.availability_zones)

  route_table_id         = module.inspection_vpc.tgw_route_table_ids[count.index]
  destination_cidr_block = "0.0.0.0/0"
  vpc_endpoint_id        = module.inspection_vpc.firewall_endpoint_ids[count.index]
}

# NFW subnet routes: 0.0.0.0/0 → NAT Gateway
resource "aws_route" "nfw_to_nat" {
  count = length(var.availability_zones)

  route_table_id         = module.inspection_vpc.nfw_route_table_ids[count.index]
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = module.inspection_vpc.nat_gateway_ids[count.index]
}

# NFW subnet routes: 10.0.0.0/8 → TGW (return traffic to spokes)
resource "aws_route" "nfw_to_tgw_rfc1918" {
  count = length(var.availability_zones)

  route_table_id         = module.inspection_vpc.nfw_route_table_ids[count.index]
  destination_cidr_block = "10.0.0.0/8"
  transit_gateway_id     = aws_ec2_transit_gateway.main.id
}

# Public subnet routes: 10.0.0.0/8 → NFW endpoints (return from internet via NAT)
resource "aws_route" "public_to_nfw" {
  count = length(var.availability_zones)

  route_table_id         = module.inspection_vpc.public_route_table_ids[count.index]
  destination_cidr_block = "10.0.0.0/8"
  vpc_endpoint_id        = module.inspection_vpc.firewall_endpoint_ids[count.index]
}
