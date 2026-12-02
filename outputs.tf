output "vpc_id" {
  description = "ID de la VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs de las subnets publicas"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs de las subnets privadas"
  value       = aws_subnet.private[*].id
}

output "web_public_ip" {
  description = "IP publica de la EC2 web"
  value       = aws_instance.web.public_ip
}

output "web_url" {
  description = "URL de la pagina de la EC2 publica"
  value       = "http://${aws_instance.web.public_ip}"
}

output "web_instance_id" {
  description = "ID de la EC2 publica (para SSM)"
  value       = aws_instance.web.id
}

output "backend_private_ip" {
  description = "IP privada de la EC2 backend"
  value       = aws_instance.backend.private_ip
}

output "bucket_name" {
  description = "Nombre del bucket S3"
  value       = aws_s3_bucket.artifacts.id
}