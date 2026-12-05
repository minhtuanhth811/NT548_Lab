output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.this.id
}

output "default_security_group_id" {
  description = "ID of the VPC Default Security Group."
  value       = aws_default_security_group.this.id
}

output "public_subnet_id" {
  description = "ID of the Public Subnet."
  value       = aws_subnet.public.id
}

output "private_subnet_id" {
  description = "ID of the Private Subnet."
  value       = aws_subnet.private.id
}

output "igw_id" {
  description = "ID of the Internet Gateway."
  value       = aws_internet_gateway.this.id
}

