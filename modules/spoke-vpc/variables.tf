variable "identifier" {
  description = "Project identifier"
  type        = string
}

variable "vpc_name" {
  description = "Name for this spoke VPC (e.g., prod, dev)"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the spoke VPC"
  type        = string
}

variable "availability_zones" {
  description = "List of AZs to deploy into"
  type        = list(string)
}

variable "transit_gateway_id" {
  description = "Transit Gateway ID to attach to"
  type        = string
}

variable "aws_region" {
  description = "AWS Region"
  type        = string
}
