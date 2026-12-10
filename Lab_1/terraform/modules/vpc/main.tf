resource "aws_vpc" "this" {
  #checkov:skip=CKV2_AWS_11:Ephemeral coursework VPC; Flow Logs storage and delivery infrastructure are deferred and must be reviewed before production.
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# Manage the VPC Default Security Group explicitly and restrict all traffic by default (CIS/AWS security best practice)
resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${var.project_name}-default-sg"
  }
}

resource "aws_subnet" "public" {
  #checkov:skip=CKV_AWS_130:Lab 1 explicitly requires automatic public IP assignment in the public subnet for the bastion.
  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-public-subnet"
    Tier = "Public"
  }
}

resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.private_subnet_cidr
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.project_name}-private-subnet"
    Tier = "Private"
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${var.project_name}-igw"
  }
}

