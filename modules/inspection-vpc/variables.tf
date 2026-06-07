variable "identifier" {
  description = "Project identifier"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the inspection VPC"
  type        = string
}

variable "availability_zones" {
  description = "List of AZs to deploy into"
  type        = list(string)
}

variable "transit_gateway_id" {
  description = "Transit Gateway ID (for reference, attachment created by caller)"
  type        = string
}
