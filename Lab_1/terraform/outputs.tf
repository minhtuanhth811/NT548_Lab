output "vpc_id" {
  description = "ID of the created VPC."
  value       = module.vpc.vpc_id
}

output "default_security_group_id" {
  description = "ID of the VPC Default Security Group."
  value       = module.vpc.default_security_group_id
}

output "public_subnet_id" {
  description = "ID of the Public Subnet."
  value       = module.vpc.public_subnet_id
}

output "private_subnet_id" {
  description = "ID of the Private Subnet."
  value       = module.vpc.private_subnet_id
}

output "internet_gateway_id" {
  description = "ID of the Internet Gateway."
  value       = module.vpc.igw_id
}

output "nat_gateway_id" {
  description = "ID of the NAT Gateway."
  value       = module.nat_gateway.nat_gateway_id
}

output "nat_gateway_public_ip" {
  description = "Elastic IP address associated with the NAT Gateway (use to verify outbound Internet from Private EC2)."
  value       = module.nat_gateway.nat_eip_public_ip
}

output "public_route_table_id" {
  description = "ID of the Public Route Table."
  value       = module.route_tables.public_route_table_id
}

output "private_route_table_id" {
  description = "ID of the Private Route Table."
  value       = module.route_tables.private_route_table_id
}

output "public_ec2_sg_id" {
  description = "ID of the Public EC2 Security Group."
  value       = module.security_groups.public_ec2_sg_id
}

output "private_ec2_sg_id" {
  description = "ID of the Private EC2 Security Group."
  value       = module.security_groups.private_ec2_sg_id
}

output "public_ec2_instance_id" {
  description = "Instance ID of the Public EC2 (Bastion Host)."
  value       = module.ec2.public_instance_id
}

output "public_ec2_public_ip" {
  description = "Public IPv4 address of the Public EC2 instance."
  value       = module.ec2.public_instance_public_ip
}

output "private_ec2_instance_id" {
  description = "Instance ID of the Private EC2."
  value       = module.ec2.private_instance_id
}

output "private_ec2_private_ip" {
  description = "Private IPv4 address of the Private EC2 instance."
  value       = module.ec2.private_instance_private_ip
}

output "ssh_public_command" {
  description = "Command to SSH directly into the Public EC2 instance."
  value       = "ssh -i <path-to-key.pem> ec2-user@${module.ec2.public_instance_public_ip}"
}

output "ssh_private_proxyjump_command" {
  description = "Command to SSH securely into the Private EC2 instance via Public EC2 (ProxyJump - no private key copied to Bastion)."
  value       = "ssh -i <path-to-key.pem> -o ProxyCommand=\"ssh -i <path-to-key.pem> -W %h:%p ec2-user@${module.ec2.public_instance_public_ip}\" ec2-user@${module.ec2.private_instance_private_ip}"
}

