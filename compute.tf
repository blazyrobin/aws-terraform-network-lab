# ---------- AMI: Amazon Linux 2023 mas reciente ----------
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# ---------- EC2 publica (web) ----------
resource "aws_instance" "web" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public[0].id
  vpc_security_group_ids = [aws_security_group.web.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2_ssm.name

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 8
    encrypted   = true
  }

  user_data = <<-EOT
    #!/bin/bash
    dnf install -y httpd
    systemctl enable --now httpd
    echo "<h1>Web publico - ${local.name_prefix}</h1><p>Host: $(hostname -f)</p>" > /var/www/html/index.html
  EOT

  user_data_replace_on_change = true

  tags = {
    Name = "${local.name_prefix}-web"
    Tier = "public"
  }
}

# ---------- EC2 privada (backend) ----------
resource "aws_instance" "backend" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.private[0].id
  vpc_security_group_ids = [aws_security_group.backend.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2_ssm.name

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 8
    encrypted   = true
  }

  user_data = <<-EOT
    #!/bin/bash
    # 1) Servidor web minimo con python3 (no hay internet para instalar paquetes)
    mkdir -p /srv/www
    echo "<h1>Backend privado - ${local.name_prefix}</h1><p>Sin IP publica ni salida a internet.</p>" > /srv/www/index.html
    systemd-run --unit=backend-web /usr/bin/python3 -m http.server 80 --directory /srv/www

    # 2) Prueba del Gateway Endpoint: subir un archivo a S3 (con reintentos)
    export AWS_DEFAULT_REGION=${var.aws_region}
    echo "backend $(hostname -f) llego a S3 por el Gateway Endpoint - $(date -u)" > /tmp/proof.txt
    for i in 1 2 3 4 5 6; do
      aws s3 cp /tmp/proof.txt s3://${aws_s3_bucket.artifacts.id}/proof/backend-endpoint-test.txt && break
      sleep 15
    done
  EOT

  user_data_replace_on_change = true

  # Dependencias que Terraform no puede deducir por referencias:
  # la ruta a S3 y los permisos deben existir antes de que el script corra.
  depends_on = [
    aws_vpc_endpoint.s3,
    aws_route_table_association.private,
    aws_iam_role_policy.s3_access,
  ]

  tags = {
    Name = "${local.name_prefix}-backend"
    Tier = "private"
  }
}