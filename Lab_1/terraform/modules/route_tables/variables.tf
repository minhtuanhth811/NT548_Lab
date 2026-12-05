variable "project_name" {
  description = "Prefix for resource naming."
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC."
  type        = string
}

variable "public_subnet_id" {
  description = "ID of the Public Subnet."
  type        = string
}

variable "private_subnet_id" {
  description = "ID of the Private Subnet."
  type        = string
}

variable "igw_id" {
  description = "ID of the Internet Gateway."
  type        = string
}

variable "nat_gateway_id" {
  description = "ID of the NAT Gateway."
  type        = string
}

