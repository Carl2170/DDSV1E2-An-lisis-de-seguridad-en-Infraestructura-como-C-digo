variable "region" {
  description = "Región por defecto para los recursos"
  type        = string
  default     = "us-east-1"
}

variable "db_password" {
  description = "Contraseña para base de datos"
  type        = string
  default     = "SuperSecreto123!"
}

variable "project_prefix" {
  description = "Prefijo para nombrado de recursos"
  type        = string
  default     = "iac-inseguro"
}
