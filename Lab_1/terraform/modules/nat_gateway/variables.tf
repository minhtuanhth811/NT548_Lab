variable "project_name" {
  description = "Prefix for resource naming."
  type        = string
}

variable "public_subnet_id" {
  description = "ID of the Public Subnet where the NAT Gateway will be placed."
  type        = string
}

