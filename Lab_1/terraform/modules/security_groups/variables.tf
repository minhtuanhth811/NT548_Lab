variable "project_name" {
  description = "Prefix for resource naming."
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC."
  type        = string
}

variable "allowed_ssh_cidr" {
  description = "Specific IPv4 CIDR block permitted to SSH into Public EC2 (e.g., 203.0.113.10/32)."
  type        = string
}

