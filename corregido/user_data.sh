#!/bin/bash
# Script de inicialización seguro

# Instalar dependencias
yum update -y
yum install -y httpd aws-cli

# Obtener secreto de SSM Parameter Store
DB_PASSWORD=$(aws ssm get-parameter \
  --name "${db_password_ssm_path}" \
  --with-decryption \
  --query 'Parameter.Value' \
  --output text)

# Configurar aplicación
echo "<h1>Servidor seguro</h1>" > /var/www/html/index.html
echo "DB_PASSWORD=${DB_PASSWORD}" > /tmp/secret.txt
chmod 600 /tmp/secret.txt

# Habilitar y iniciar servicios
systemctl enable httpd
systemctl start httpd