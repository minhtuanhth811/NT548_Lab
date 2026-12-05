variable "project_name" {
  description = "Prefix for resource naming."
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

variable "public_sg_id" {
  description = "Security Group ID for the Public EC2 instance."
  type        = string
}

variable "private_sg_id" {
  description = "Security Group ID for the Private EC2 instance."
  type        = string
}

variable "key_name" {
  description = "EC2 Key Pair name for SSH access."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type."
  type        = string
}

