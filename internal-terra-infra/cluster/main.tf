data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-noble-24.04-amd64-server-*"]
  }
}

locals {
  cloud_init = <<-EOT
    #cloud-config
    package_update: true
    packages:
      - curl
      - fail2ban
    runcmd:
      - sed -i 's/^#*PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config
      - systemctl restart ssh || systemctl restart sshd
  EOT
}

resource "aws_instance" "control_plane" {
  count                  = var.control_plane_count
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.control_plane_instance_type
  subnet_id              = var.platform_subnet_ids[count.index % length(var.platform_subnet_ids)]
  vpc_security_group_ids = [var.internal_security_group_id]
  iam_instance_profile   = var.iam_instance_profile_name
  key_name               = var.key_pair_name
  user_data              = local.cloud_init

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 40
    encrypted   = true
  }

  tags = {
    Name = "${var.cluster_name}-control-${format("%02d", count.index + 1)}"
    Role = "control-plane"
  }
}

resource "aws_instance" "worker" {
  count                  = var.worker_count
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.worker_instance_type
  subnet_id              = var.app_subnet_ids[count.index % length(var.app_subnet_ids)]
  vpc_security_group_ids = [var.internal_security_group_id]
  iam_instance_profile   = var.iam_instance_profile_name
  key_name               = var.key_pair_name
  user_data              = local.cloud_init

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 60
    encrypted   = true
  }

  tags = {
    Name = "${var.cluster_name}-worker-${format("%02d", count.index + 1)}"
    Role = "worker"
  }
}

resource "aws_instance" "edge" {
  count                       = var.edge_count
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.edge_instance_type
  subnet_id                   = var.edge_subnet_ids[count.index % length(var.edge_subnet_ids)]
  vpc_security_group_ids      = [var.edge_security_group_id]
  iam_instance_profile        = var.iam_instance_profile_name
  associate_public_ip_address = true
  key_name                    = var.key_pair_name
  user_data                   = local.cloud_init

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 20
    encrypted   = true
  }

  tags = {
    Name = "${var.cluster_name}-edge-${format("%02d", count.index + 1)}"
    Role = "edge"
  }
}
