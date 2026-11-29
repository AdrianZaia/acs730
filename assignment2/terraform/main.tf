terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
  }
  backend "s3" {
    bucket = "acs730-tfstate-973858201364"
    key    = "assignment2/terraform.tfstate"
    region = "us-east-1"
  }
}

provider "aws" { region = "us-east-1" }

variable "ami_id"           { default = "" }
variable "flow"             { default = "ansible" }
variable "instance_profile" { default = "LabInstanceProfile" }

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}
data "aws_vpc" "default" { default = true }
data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

resource "aws_security_group" "web" {
  name_prefix = "assignment2-web-"
  vpc_id      = data.aws_vpc.default.id
  ingress {
    description = "HTTP only, no SSH"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "web" {
  ami                         = var.ami_id != "" ? var.ami_id : data.aws_ssm_parameter.al2023.value
  instance_type               = "t3.micro"
  subnet_id                   = tolist(data.aws_subnets.default.ids)[0]
  vpc_security_group_ids      = [aws_security_group.web.id]
  iam_instance_profile        = var.instance_profile
  associate_public_ip_address = true
  tags = {
    Name    = "assignment2-${var.flow}"
    Project = "assignment2"
    Role    = "web"
    Flow    = var.flow
  }
}

output "public_ip"   { value = aws_instance.web.public_ip }
output "instance_id" { value = aws_instance.web.id }
