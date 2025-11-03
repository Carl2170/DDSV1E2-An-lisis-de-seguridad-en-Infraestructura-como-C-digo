terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "aws" {
  region = var.region
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnet_ids" "default" {
  vpc_id = data.aws_vpc.default.id
}

# Security Group mejorado
resource "aws_security_group" "restricted_sg" {
  name        = "${var.project_prefix}-restricted-sg"
  description = "SG con acceso restringido"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH desde IPs específicas"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ssh_cidr]
  }

  ingress {
    description = "HTTP desde cualquier lugar"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS desde cualquier lugar"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Egreso controlado"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Environment = var.environment
  }
}

# Bucket S3 seguro
resource "aws_s3_bucket" "demo_bucket" {
  bucket = "${var.project_prefix}-demo-${random_id.suffix.hex}"

  tags = {
    Environment = var.environment
  }
}

resource "aws_s3_bucket_ownership_controls" "demo_bucket_ownership" {
  bucket = aws_s3_bucket.demo_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "demo_bucket_pab" {
  bucket = aws_s3_bucket.demo_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "demo_bucket_versioning" {
  bucket = aws_s3_bucket.demo_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Política IAM segura con principio de mínimo privilegio
data "aws_iam_policy_document" "restricted_access" {
  statement {
    sid    = "S3ReadOnlyAccess"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:ListBucket"
    ]
    resources = [
      aws_s3_bucket.demo_bucket.arn,
      "${aws_s3_bucket.demo_bucket.arn}/*"
    ]
  }

  statement {
    sid    = "EC2DescribeInstances"
    effect = "Allow"
    actions = [
      "ec2:DescribeInstances"
    ]
    resources = ["*"]
  }
}

resource "aws_iam_user" "demo_user" {
  name = "${var.project_prefix}-user"
  path = "/system/"

  tags = {
    Environment = var.environment
  }
}

resource "aws_iam_policy" "restricted_policy" {
  name        = "${var.project_prefix}-restricted-policy"
  description = "Política con permisos restringidos"
  policy      = data.aws_iam_policy_document.restricted_access.json
}

resource "aws_iam_user_policy_attachment" "attach_restricted" {
  user       = aws_iam_user.demo_user.name
  policy_arn = aws_iam_policy.restricted_policy.arn
}

# Instancia EC2 segura
data "aws_ami" "al2" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "web" {
  ami           = data.aws_ami.al2.id
  instance_type = var.instance_type
  subnet_id     = element(data.aws_subnet_ids.default.ids, 0)

  vpc_security_group_ids      = [aws_security_group.restricted_sg.id]
  associate_public_ip_address = true

  # Usar SSM Parameter Store para secretos
  user_data = base64encode(templatefile("${path.module}/user_data.sh", {
    db_password_ssm_path = var.db_password_ssm_path
  }))

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    encrypted = true
  }

  tags = {
    Name        = "${var.project_prefix}-web-server"
    Environment = var.environment
  }
}

# Secretos en SSM Parameter Store
resource "aws_ssm_parameter" "db_password" {
  name        = "/${var.project_prefix}/database/password"
  description = "Contraseña de la base de datos"
  type        = "SecureString"
  value       = var.db_password

  tags = {
    Environment = var.environment
  }
}

resource "random_id" "suffix" {
  byte_length = 2
}