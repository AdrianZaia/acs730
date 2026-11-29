packer {
  required_plugins {
    amazon = { source = "github.com/hashicorp/amazon", version = ">= 1.3.0" }
  }
}

locals { stamp = formatdate("YYYYMMDD-hhmmss", timestamp()) }

source "amazon-ebs" "golden" {
  region        = "us-east-1"
  instance_type = "t3.micro"
  ssh_username  = "ec2-user"
  ami_name      = "assignment2-golden-${local.stamp}"
  source_ami_filter {
    filters = {
      name                = "al2023-ami-2023.*-x86_64"
      virtualization-type = "hvm"
      root-device-type    = "ebs"
    }
    owners      = ["amazon"]
    most_recent = true
  }
  tags          = { Name = "assignment2-golden", Project = "assignment2" }
  snapshot_tags = { Name = "assignment2-golden", Project = "assignment2" }
}

build {
  sources = ["source.amazon-ebs.golden"]

  provisioner "shell" {
    inline = [
      "sudo dnf install -y nginx",
      "echo 'server_tokens off;' | sudo tee /etc/nginx/conf.d/hardening.conf",
      "echo '<!DOCTYPE html><html><head><title>Assignment 2</title></head><body><h1>Assignment 2</h1><p>Baked into the golden AMI</p></body></html>' | sudo tee /usr/share/nginx/html/index.html",
      "sudo systemctl enable nginx"
    ]
  }
}
