output "ami_id" {
  description = "Amazon Linux 2023 AMI ID used for both instances."
  value       = data.aws_ami.al2023.id
}

output "public_instance_id" {
  description = "Instance ID of the Public EC2."
  value       = aws_instance.public.id
}

output "public_instance_public_ip" {
  description = "Public IPv4 address of the Public EC2."
  value       = aws_instance.public.public_ip
}

output "public_instance_private_ip" {
  description = "Private IPv4 address of the Public EC2."
  value       = aws_instance.public.private_ip
}

output "private_instance_id" {
  description = "Instance ID of the Private EC2."
  value       = aws_instance.private.id
}

output "private_instance_private_ip" {
  description = "Private IPv4 address of the Private EC2."
  value       = aws_instance.private.private_ip
}

