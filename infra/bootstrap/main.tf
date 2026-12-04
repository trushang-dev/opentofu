# Bootstrap: creates the S3 bucket used to store remote state for all environments.
# Run once per AWS account. State for this stack stays local.
#
# Usage:
#   tofu init
#   tofu apply -var="state_bucket_name=<your-globally-unique-name>"

terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "three-tier-infra"
      ManagedBy = "opentofu"
      Module    = "bootstrap"
    }
  }
}

variable "state_bucket_name" {
  type        = string
  description = "Globally unique S3 bucket name for OpenTofu remote state"
}

variable "region" {
  type        = string
  description = "AWS region"
  default     = "ap-south-1"
}

resource "aws_s3_bucket" "state" {
  bucket = var.state_bucket_name

  tags = {
    Name = var.state_bucket_name
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Deny any request that does not use TLS
resource "aws_s3_bucket_policy" "state_tls_only" {
  bucket = aws_s3_bucket.state.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyNonTLS"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.state.arn,
          "${aws_s3_bucket.state.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

output "state_bucket_name" {
  value       = aws_s3_bucket.state.bucket
  description = "Name of the S3 bucket — copy this into envs/*/backend.tf"
}

output "state_bucket_arn" {
  value       = aws_s3_bucket.state.arn
  description = "ARN of the S3 state bucket"
}
