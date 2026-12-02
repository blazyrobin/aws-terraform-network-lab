# ---------- SG de la capa pública ----------
resource "aws_security_group" "web" {
  name        = "${local.name_prefix}-web-sg"
  description = "Permite HTTP desde internet a la instancia publica"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-web-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "web_http" {
  security_group_id = aws_security_group.web.id
  description       = "HTTP desde internet"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "web_all" {
  security_group_id = aws_security_group.web.id
  description       = "Salida libre (SSM, actualizaciones, trafico a backend)"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ---------- SG de la capa privada ----------
resource "aws_security_group" "backend" {
  name        = "${local.name_prefix}-backend-sg"
  description = "Solo acepta trafico desde el SG web"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-backend-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "backend_from_web" {
  security_group_id            = aws_security_group.backend.id
  description                  = "HTTP solo desde el SG web"
  referenced_security_group_id = aws_security_group.web.id
  from_port                    = 80
  to_port                      = 80
  ip_protocol                  = "tcp"
}

# Salida HTTPS hacia S3 mediante la prefix list del Gateway Endpoint
resource "aws_vpc_security_group_egress_rule" "backend_s3" {
  security_group_id = aws_security_group.backend.id
  description       = "HTTPS hacia S3 via Gateway Endpoint"
  prefix_list_id    = aws_vpc_endpoint.s3.prefix_list_id
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}