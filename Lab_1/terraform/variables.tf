variable "aws_region" {
  description = "AWS region to deploy the infrastructure (AWS Academy default: us-east-1)."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefix used for naming and tagging AWS resources."
  type        = string
  default     = "nt548-lab01-tf"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid IPv4 CIDR block (e.g., 10.0.0.0/16)."
  }
}

variable "public_subnet_cidr" {
  description = "CIDR block for the Public Subnet."
  type        = string
  default     = "10.0.1.0/24"

  validation {
    condition     = can(cidrhost(var.public_subnet_cidr, 0))
    error_message = "public_subnet_cidr must be a valid IPv4 CIDR block (e.g., 10.0.1.0/24)."
  }
}

variable "private_subnet_cidr" {
  description = "CIDR block for the Private Subnet."
  type        = string
  default     = "10.0.2.0/24"

  validation {
    condition     = can(cidrhost(var.private_subnet_cidr, 0))
    error_message = "private_subnet_cidr must be a valid IPv4 CIDR block (e.g., 10.0.2.0/24)."
  }
}

variable "availability_zone" {
  description = "Availability Zone for subnets. Leave empty to automatically pick the first available AZ in the region."
  type        = string
  default     = ""
}

variable "allowed_ssh_cidr" {
  description = "Your specific public IPv4 CIDR allowed to SSH into the Public EC2 instance (e.g., 203.0.113.10/32). Must NOT be 0.0.0.0/0."
  type        = string

  validation {
    condition     = can(cidrhost(var.allowed_ssh_cidr, 0)) && var.allowed_ssh_cidr != "0.0.0.0/0"
    error_message = "allowed_ssh_cidr must be a valid CIDR block and MUST NOT be 0.0.0.0/0 (use <YOUR_IP>/32)."
  }
}

variable "key_name" {
  description = "Name of an existing EC2 Key Pair in AWS (AWS Academy Learner Lab default: vockey)."
  type        = string
  default     = "vockey"
}

variable "instance_type" {
  description = "EC2 instance type for Public and Private instances."
  type        = string
  default     = "t3.micro"

  validation {
    condition     = contains(["t2.micro", "t3.micro", "t3.small"], var.instance_type)
    error_message = "instance_type must be one of: t2.micro, t3.micro, t3.small."
  }
}

