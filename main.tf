terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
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

resource "aws_security_group" "open_sg" {
  name        = "${var.project_prefix}-open-sg"
  description = "SG con puertos abiertos"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH abierto"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP abierto"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Egreso completo"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_s3_bucket" "demo_bucket" {
  bucket = "${var.project_prefix}-demo-${random_id.suffix.hex}"
}

resource "aws_s3_bucket_ownership_controls" "demo_bucket_ownership" {
  bucket = aws_s3_bucket.demo_bucket.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_public_access_block" "demo_bucket_pab" {
  bucket                  = aws_s3_bucket.demo_bucket.id
  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_policy" "demo_bucket_policy" {
  bucket = aws_s3_bucket.demo_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "PublicReadGetObject"
        Effect    = "Allow"
        Principal = "*"
        Action    = ["s3:GetObject", "s3:ListBucket"]
        Resource  = [
          aws_s3_bucket.demo_bucket.arn,
          "${aws_s3_bucket.demo_bucket.arn}/*"
        ]
      }
    ]
  })
}

resource "aws_s3_bucket_versioning" "demo_bucket_versioning" {
  bucket = aws_s3_bucket.demo_bucket.id
  versioning_configuration {
    status = "Suspended"
  }
}

data "aws_iam_policy_document" "insecure_full_access" {
  statement {
    sid       = "InsecureAll"
    effect    = "Allow"
    actions   = ["*"]
    resources = ["*"]
  }
}

resource "aws_iam_user" "demo_user" {
  name = "${var.project_prefix}-user"
}

resource "aws_iam_policy" "insecure_policy" {
  name   = "${var.project_prefix}-insecure-policy"
  policy = data.aws_iam_policy_document.insecure_full_access.json
}

resource "aws_iam_user_policy_attachment" "attach_insecure" {
  user       = aws_iam_user.demo_user.name
  policy_arn = aws_iam_policy.insecure_policy.arn
}

data "aws_ami" "al2" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
}

resource "aws_instance" "web" {
  ami           = data.aws_ami.al2.id
  instance_type = "t2.micro"
  subnet_id     = element(data.aws_subnet_ids.default.ids, 0)

  vpc_security_group_ids      = [aws_security_group.open_sg.id]
  associate_public_ip_address = true

  user_data = <<-EOT
              #!/bin/bash
              echo "DB_PASSWORD=${var.db_password}" > /tmp/secret.txt
              yum update -y
              yum install -y httpd
              echo "<h1>Servidor inseguro</h1>" > /var/www/html/index.html
              systemctl enable httpd
              systemctl start httpd
              EOT

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "optional"
  }
}

resource "random_id" "suffix" {
  byte_length = 2
}
