output "bucket_name" {
  description = "Nombre del bucket S3 creado"
  value       = aws_s3_bucket.demo_bucket.bucket
}

output "instance_public_ip" {
  description = "IP pública de la instancia"
  value       = aws_instance.web.public_ip
  sensitive   = false
}
