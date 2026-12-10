# Public EC2 Security Group: allows SSH (22) strictly from the user's specific IP CIDR
resource "aws_security_group" "public_ec2" {
  #checkov:skip=CKV2_AWS_5:Checkov 3.2.495 misses the cross-module attachment; output public_ec2_sg_id is passed to module.ec2.public_sg_id and used in aws_instance.public.vpc_security_group_ids.
  name        = "${var.project_name}-public-ec2-sg"
  description = "Allow SSH inbound only from the specified user IP address"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.project_name}-public-ec2-sg"
    Tier = "Public"
  }
}

resource "aws_vpc_security_group_ingress_rule" "public_ssh" {
  security_group_id = aws_security_group.public_ec2.id
  description       = "SSH access from authorized user IP only"
  cidr_ipv4         = var.allowed_ssh_cidr
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "public_all_outbound" {
  security_group_id = aws_security_group.public_ec2.id
  description       = "Allow outbound traffic for SSH to private instances and package updates"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# Private EC2 Security Group: allows SSH (22) and ICMP strictly from Public EC2 Security Group
resource "aws_security_group" "private_ec2" {
  #checkov:skip=CKV2_AWS_5:Checkov 3.2.495 misses the cross-module attachment; output private_ec2_sg_id is passed to module.ec2.private_sg_id and used in aws_instance.private.vpc_security_group_ids.
  name        = "${var.project_name}-private-ec2-sg"
  description = "Allow SSH and ICMP inbound strictly from Public EC2 Security Group"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.project_name}-private-ec2-sg"
    Tier = "Private"
  }
}

resource "aws_vpc_security_group_ingress_rule" "private_ssh_from_public" {
  #checkov:skip=CKV_AWS_24:Checkov 3.2.495 does not recognize referenced_security_group_id here; source is the public SG, with no public CIDR.
  security_group_id            = aws_security_group.private_ec2.id
  description                  = "SSH access only from Public EC2 Security Group"
  referenced_security_group_id = aws_security_group.public_ec2.id
  from_port                    = 22
  to_port                      = 22
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "private_icmp_from_public" {
  #checkov:skip=CKV_AWS_277:Checkov 3.2.495 does not recognize referenced_security_group_id here; ICMP is allowed only from the public SG, with no public CIDR.
  security_group_id            = aws_security_group.private_ec2.id
  description                  = "ICMP ping only from Public EC2 Security Group for connectivity testing"
  referenced_security_group_id = aws_security_group.public_ec2.id
  from_port                    = -1
  to_port                      = -1
  ip_protocol                  = "icmp"
}

resource "aws_vpc_security_group_egress_rule" "private_all_outbound" {
  security_group_id = aws_security_group.private_ec2.id
  description       = "Allow outbound traffic through NAT Gateway"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

