# Dynamically look up the latest Amazon Linux 2023 AMI (x86_64) in the current region
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-kernel-*-x86_64"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

resource "aws_instance" "public" {
  #checkov:skip=CKV_AWS_88:Lab 1 requires a public bastion; SSH is restricted by the public security group.
  #checkov:skip=CKV_AWS_126:Lab-only cost exception; retain basic EC2 monitoring and revisit detailed monitoring before production.
  #checkov:skip=CKV2_AWS_41:SSH-only lab host does not call AWS APIs; attach a least-privilege instance profile if that changes.
  ami           = data.aws_ami.al2023.id
  instance_type = var.instance_type
  # T3 types allowed by the root module support EBS optimization; t2.micro does not.
  ebs_optimized               = var.instance_type == "t2.micro" ? false : true
  subnet_id                   = var.public_subnet_id
  vpc_security_group_ids      = [var.public_sg_id]
  key_name                    = var.key_name
  associate_public_ip_address = true

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name = "${var.project_name}-public-ec2"
    Role = "Bastion"
    Tier = "Public"
  }
}

resource "aws_instance" "private" {
  #checkov:skip=CKV_AWS_126:Lab-only cost exception; retain basic EC2 monitoring and revisit detailed monitoring before production.
  #checkov:skip=CKV2_AWS_41:SSH-only lab host does not call AWS APIs; attach a least-privilege instance profile if that changes.
  ami           = data.aws_ami.al2023.id
  instance_type = var.instance_type
  # T3 types allowed by the root module support EBS optimization; t2.micro does not.
  ebs_optimized               = var.instance_type == "t2.micro" ? false : true
  subnet_id                   = var.private_subnet_id
  vpc_security_group_ids      = [var.private_sg_id]
  key_name                    = var.key_name
  associate_public_ip_address = false

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name = "${var.project_name}-private-ec2"
    Role = "PrivateApp"
    Tier = "Private"
  }
}

