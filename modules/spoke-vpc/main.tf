# --- modules/spoke-vpc/main.tf ---
# Spoke VPC with workload subnets and TGW attachment

# ---------- VPC ----------
resource "aws_vpc" "spoke" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.vpc_name}-${var.identifier}"
  }
}

# ---------- SUBNETS ----------
# Workload (private) subnets
resource "aws_subnet" "workload" {
  count = length(var.availability_zones)

  vpc_id            = aws_vpc.spoke.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 1)
  availability_zone = var.availability_zones[count.index]

  tags = {
    Name = "${var.vpc_name}-workload-${var.availability_zones[count.index]}-${var.identifier}"
  }
}

# TGW attachment subnets
resource "aws_subnet" "tgw" {
  count = length(var.availability_zones)

  vpc_id            = aws_vpc.spoke.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 100)
  availability_zone = var.availability_zones[count.index]

  tags = {
    Name = "${var.vpc_name}-tgw-${var.availability_zones[count.index]}-${var.identifier}"
  }
}

# ---------- ROUTE TABLES ----------
resource "aws_route_table" "workload" {
  count  = length(var.availability_zones)
  vpc_id = aws_vpc.spoke.id

  route {
    cidr_block         = "0.0.0.0/0"
    transit_gateway_id = var.transit_gateway_id
  }

  tags = {
    Name = "${var.vpc_name}-workload-rtb-${var.availability_zones[count.index]}-${var.identifier}"
  }
}

resource "aws_route_table_association" "workload" {
  count = length(var.availability_zones)

  subnet_id      = aws_subnet.workload[count.index].id
  route_table_id = aws_route_table.workload[count.index].id
}

resource "aws_route_table" "tgw" {
  vpc_id = aws_vpc.spoke.id

  tags = {
    Name = "${var.vpc_name}-tgw-rtb-${var.identifier}"
  }
}

resource "aws_route_table_association" "tgw" {
  count = length(var.availability_zones)

  subnet_id      = aws_subnet.tgw[count.index].id
  route_table_id = aws_route_table.tgw.id
}

# ---------- TGW ATTACHMENT ----------
resource "aws_ec2_transit_gateway_vpc_attachment" "spoke" {
  subnet_ids                                      = aws_subnet.tgw[*].id
  transit_gateway_id                              = var.transit_gateway_id
  vpc_id                                          = aws_vpc.spoke.id
  transit_gateway_default_route_table_association = false
  transit_gateway_default_route_table_propagation = false

  tags = {
    Name = "tgw-attach-${var.vpc_name}-${var.identifier}"
  }
}

# ---------- VPC ENDPOINTS (SSM) ----------
resource "aws_security_group" "ssm_endpoints" {
  name_prefix = "${var.vpc_name}-ssm-"
  vpc_id      = aws_vpc.spoke.id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.vpc_name}-ssm-sg-${var.identifier}"
  }
}

resource "aws_vpc_endpoint" "ssm" {
  vpc_id              = aws_vpc.spoke.id
  service_name        = "com.amazonaws.${var.aws_region}.ssm"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.workload[*].id
  security_group_ids  = [aws_security_group.ssm_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name = "${var.vpc_name}-ssm-endpoint-${var.identifier}"
  }
}

resource "aws_vpc_endpoint" "ssm_messages" {
  vpc_id              = aws_vpc.spoke.id
  service_name        = "com.amazonaws.${var.aws_region}.ssmmessages"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.workload[*].id
  security_group_ids  = [aws_security_group.ssm_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name = "${var.vpc_name}-ssmmessages-endpoint-${var.identifier}"
  }
}

resource "aws_vpc_endpoint" "ec2_messages" {
  vpc_id              = aws_vpc.spoke.id
  service_name        = "com.amazonaws.${var.aws_region}.ec2messages"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.workload[*].id
  security_group_ids  = [aws_security_group.ssm_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name = "${var.vpc_name}-ec2messages-endpoint-${var.identifier}"
  }
}

# ---------- EC2 INSTANCE (Test workload) ----------
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_iam_role" "ssm_role" {
  name_prefix = "${var.vpc_name}-ssm-"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })

  tags = {
    Name = "${var.vpc_name}-ssm-role-${var.identifier}"
  }
}

resource "aws_iam_role_policy_attachment" "ssm_managed" {
  role       = aws_iam_role.ssm_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ssm" {
  name_prefix = "${var.vpc_name}-ssm-"
  role        = aws_iam_role.ssm_role.name
}

resource "aws_security_group" "workload" {
  name_prefix = "${var.vpc_name}-workload-"
  vpc_id      = aws_vpc.spoke.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow ICMP from 10.0.0.0/8 (east-west testing)
  ingress {
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = ["10.0.0.0/8"]
  }

  tags = {
    Name = "${var.vpc_name}-workload-sg-${var.identifier}"
  }
}

resource "aws_instance" "workload" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.workload[0].id
  iam_instance_profile   = aws_iam_instance_profile.ssm.name
  vpc_security_group_ids = [aws_security_group.workload.id]

  metadata_options {
    http_tokens   = "required"
    http_endpoint = "enabled"
  }

  tags = {
    Name = "${var.vpc_name}-workload-instance-${var.identifier}"
  }
}
