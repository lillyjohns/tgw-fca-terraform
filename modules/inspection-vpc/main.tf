# --- modules/inspection-vpc/main.tf ---
# Inspection VPC with AWS Network Firewall, NAT Gateways, and IGW

# ---------- VPC ----------
resource "aws_vpc" "inspection" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "inspection-vpc-${var.identifier}"
  }
}

# ---------- INTERNET GATEWAY ----------
resource "aws_internet_gateway" "inspection" {
  vpc_id = aws_vpc.inspection.id

  tags = {
    Name = "igw-inspection-${var.identifier}"
  }
}

# ---------- SUBNETS ----------
# Public subnets (NAT Gateways + IGW route)
resource "aws_subnet" "public" {
  count = length(var.availability_zones)

  vpc_id                  = aws_vpc.inspection.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 4, count.index)
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name = "inspection-public-${var.availability_zones[count.index]}-${var.identifier}"
  }
}

# Firewall endpoint subnets
resource "aws_subnet" "firewall" {
  count = length(var.availability_zones)

  vpc_id            = aws_vpc.inspection.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 4, count.index + 4)
  availability_zone = var.availability_zones[count.index]

  tags = {
    Name = "inspection-firewall-${var.availability_zones[count.index]}-${var.identifier}"
  }
}

# TGW attachment subnets
resource "aws_subnet" "tgw" {
  count = length(var.availability_zones)

  vpc_id            = aws_vpc.inspection.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 4, count.index + 8)
  availability_zone = var.availability_zones[count.index]

  tags = {
    Name = "inspection-tgw-${var.availability_zones[count.index]}-${var.identifier}"
  }
}

# ---------- NAT GATEWAYS ----------
resource "aws_eip" "nat" {
  count  = length(var.availability_zones)
  domain = "vpc"

  tags = {
    Name = "eip-nat-${var.availability_zones[count.index]}-${var.identifier}"
  }
}

resource "aws_nat_gateway" "inspection" {
  count = length(var.availability_zones)

  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id

  tags = {
    Name = "nat-${var.availability_zones[count.index]}-${var.identifier}"
  }

  depends_on = [aws_internet_gateway.inspection]
}

# ---------- ROUTE TABLES ----------
# Public subnet route tables (IGW route)
resource "aws_route_table" "public" {
  count  = length(var.availability_zones)
  vpc_id = aws_vpc.inspection.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.inspection.id
  }

  tags = {
    Name = "rtb-public-${var.availability_zones[count.index]}-${var.identifier}"
  }
}

resource "aws_route_table_association" "public" {
  count = length(var.availability_zones)

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public[count.index].id
}

# Firewall subnet route tables (routes added by caller)
resource "aws_route_table" "firewall" {
  count  = length(var.availability_zones)
  vpc_id = aws_vpc.inspection.id

  tags = {
    Name = "rtb-firewall-${var.availability_zones[count.index]}-${var.identifier}"
  }
}

resource "aws_route_table_association" "firewall" {
  count = length(var.availability_zones)

  subnet_id      = aws_subnet.firewall[count.index].id
  route_table_id = aws_route_table.firewall[count.index].id
}

# TGW subnet route tables (routes added by caller)
resource "aws_route_table" "tgw" {
  count  = length(var.availability_zones)
  vpc_id = aws_vpc.inspection.id

  tags = {
    Name = "rtb-tgw-${var.availability_zones[count.index]}-${var.identifier}"
  }
}

resource "aws_route_table_association" "tgw" {
  count = length(var.availability_zones)

  subnet_id      = aws_subnet.tgw[count.index].id
  route_table_id = aws_route_table.tgw[count.index].id
}

# ---------- AWS NETWORK FIREWALL ----------
resource "aws_networkfirewall_firewall_policy" "inspection" {
  name = "nfw-policy-${var.identifier}"

  firewall_policy {
    stateless_default_actions          = ["aws:forward_to_sfe"]
    stateless_fragment_default_actions = ["aws:forward_to_sfe"]

    stateless_rule_group_reference {
      priority     = 10
      resource_arn = aws_networkfirewall_rule_group.drop_remote.arn
    }

    stateful_engine_options {
      rule_order = "STRICT_ORDER"
    }
    stateful_default_actions = ["aws:drop_strict", "aws:alert_strict"]

    stateful_rule_group_reference {
      priority     = 10
      resource_arn = aws_networkfirewall_rule_group.allow_https.arn
    }
    stateful_rule_group_reference {
      priority     = 20
      resource_arn = aws_networkfirewall_rule_group.allow_domains.arn
    }
  }

  tags = {
    Name = "nfw-policy-${var.identifier}"
  }
}

# Stateless: Drop SSH/RDP
resource "aws_networkfirewall_rule_group" "drop_remote" {
  capacity = 10
  name     = "drop-remote-${var.identifier}"
  type     = "STATELESS"

  rule_group {
    rules_source {
      stateless_rules_and_custom_actions {
        stateless_rule {
          priority = 1
          rule_definition {
            actions = ["aws:drop"]
            match_attributes {
              protocols = [6]
              source {
                address_definition = "0.0.0.0/0"
              }
              source_port {
                from_port = 0
                to_port   = 65535
              }
              destination {
                address_definition = "0.0.0.0/0"
              }
              destination_port {
                from_port = 22
                to_port   = 22
              }
            }
          }
        }
        stateless_rule {
          priority = 2
          rule_definition {
            actions = ["aws:drop"]
            match_attributes {
              protocols = [6]
              source {
                address_definition = "0.0.0.0/0"
              }
              source_port {
                from_port = 0
                to_port   = 65535
              }
              destination {
                address_definition = "0.0.0.0/0"
              }
              destination_port {
                from_port = 3389
                to_port   = 3389
              }
            }
          }
        }
      }
    }
  }

  tags = {
    Name = "drop-remote-${var.identifier}"
  }
}

# Stateful: Allow TCP 443
resource "aws_networkfirewall_rule_group" "allow_https" {
  capacity = 10
  name     = "allow-https-${var.identifier}"
  type     = "STATEFUL"

  rule_group {
    rule_variables {
      ip_sets {
        key = "NETWORK"
        ip_set {
          definition = ["10.0.0.0/8"]
        }
      }
    }
    rules_source {
      rules_string = <<-EOF
        pass tcp $NETWORK any <> $EXTERNAL_NET 443 (msg:"Allow HTTPS outbound"; flow:not_established; sid:100001; rev:1;)
        pass tcp $NETWORK any <> $EXTERNAL_NET 80 (msg:"Allow HTTP outbound"; flow:not_established; sid:100002; rev:1;)
      EOF
    }
    stateful_rule_options {
      rule_order = "STRICT_ORDER"
    }
  }

  tags = {
    Name = "allow-https-${var.identifier}"
  }
}

# Stateful: Allow specific domains
resource "aws_networkfirewall_rule_group" "allow_domains" {
  capacity = 100
  name     = "allow-domains-${var.identifier}"
  type     = "STATEFUL"

  rule_group {
    rule_variables {
      ip_sets {
        key = "HOME_NET"
        ip_set {
          definition = ["10.0.0.0/8"]
        }
      }
    }
    rules_source {
      rules_source_list {
        generated_rules_type = "ALLOWLIST"
        target_types         = ["TLS_SNI", "HTTP_HOST"]
        targets              = [".amazon.com", ".amazonaws.com", ".google.com"]
      }
    }
    stateful_rule_options {
      rule_order = "STRICT_ORDER"
    }
  }

  tags = {
    Name = "allow-domains-${var.identifier}"
  }
}

# Network Firewall
resource "aws_networkfirewall_firewall" "inspection" {
  name                = "nfw-${var.identifier}"
  firewall_policy_arn = aws_networkfirewall_firewall_policy.inspection.arn
  vpc_id              = aws_vpc.inspection.id

  dynamic "subnet_mapping" {
    for_each = aws_subnet.firewall[*].id
    content {
      subnet_id = subnet_mapping.value
    }
  }

  tags = {
    Name = "nfw-${var.identifier}"
  }
}

# Extract firewall endpoint IDs per AZ
locals {
  firewall_endpoint_ids = [
    for az in var.availability_zones :
    [for ep in aws_networkfirewall_firewall.inspection.firewall_status[0].sync_states :
      ep.attachment[0].endpoint_id
      if ep.availability_zone == az
    ][0]
  ]
}
