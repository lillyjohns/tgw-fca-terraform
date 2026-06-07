variable "transit_gateway_id" {
  description = "Transit Gateway ID to apply FCA policy to"
  type        = string
}

variable "inspection_attachment_id" {
  description = "TGW Attachment ID for the inspection VPC (middlebox)"
  type        = string
}

variable "identifier" {
  description = "Project identifier"
  type        = string
}

variable "aws_region" {
  description = "AWS Region"
  type        = string
}
