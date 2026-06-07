variable "aws_region" {
  description = "AWS Region for deployment"
  type        = string
  default     = "us-east-2"
}

variable "network_account_id" {
  description = "AWS Account ID for the Network account"
  type        = string
  default     = "813180854139"
}

variable "prod_account_id" {
  description = "AWS Account ID for the Production spoke account"
  type        = string
  default     = "028857427225"
}

variable "dev_account_id" {
  description = "AWS Account ID for the Development spoke account"
  type        = string
  default     = "084027048933"
}

variable "assume_role_name" {
  description = "IAM role name to assume in target accounts"
  type        = string
  default     = "OrganizationAccountAccessRole"
}

variable "identifier" {
  description = "Project identifier for resource naming"
  type        = string
  default     = "tgw-fca-demo"
}

variable "prod_vpc_cidr" {
  description = "CIDR block for the Production VPC"
  type        = string
  default     = "10.1.0.0/16"
}

variable "dev_vpc_cidr" {
  description = "CIDR block for the Development VPC"
  type        = string
  default     = "10.2.0.0/16"
}

variable "availability_zones" {
  description = "Availability zones to use"
  type        = list(string)
  default     = ["us-east-2a", "us-east-2b"]
}

variable "spoke_route_table_id" {
  description = "TGW Route Table ID for spoke attachments (from network-account output)"
  type        = string
}

variable "inspection_route_table_id" {
  description = "TGW Route Table ID for inspection attachment (from network-account output)"
  type        = string
}
