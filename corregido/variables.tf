variable "region" {
  description = "Región de AWS donde desplegar los recursos"
  type        = string
  default     = "us-east-1"
}

variable "project_prefix" {
  description = "Prefijo para nombres de recursos"
  type        = string
  default     = "demo"
}

variable "environment" {
  description = "Entorno de despliegue"
  type        = string
  default     = "development"
}

variable "allowed_ssh_cidr" {
  description = "CIDR bloque permitido para acceso SSH"
  type        = string
  default     = "10.0.0.0/16"
}

variable "instance_type" {
  description = "Tipo de instancia EC2"
  type        = string
  default     = "t2.micro"
}

variable "db_password" {
  description = "Contraseña de base de datos"
  type        = string
  sensitive   = true
}

variable "db_password_ssm_path" {
  description = "Ruta SSM Parameter Store para la contraseña de BD"
  type        = string
  default     = "/demo/database/password"
}