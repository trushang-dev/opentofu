# Bootstrap module: Creates S3 bucket for OpenTofu state with encryption and versioning
# This should be run once per AWS account/region

terraform {
  required_version = ">= 1.8.0"
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "ap-south-1"
  
  default_tags {
    tags = {
      Project   = "three-tier-infra"
      ManagedBy = "opentofu"
      Module    = "bootstrap"
    }
  }
}

resource "aws_kms_key" "state_bucket_key" {
  description             = "KMS key for encrypting OpenTofu state bucket"
  deletion_window_in_days = 30
  enable_key_rotation     = true
  
  tags = {
    Name = "three-tier-state-bucket-key"
  }
}

resource "aws_kms_alias" "state_bucket_key_alias" {
  name          = "alias/three-tier-state-bucket-key"
  target_key_id = aws_kms_key.state_bucket_key.key_id
}

resource "aws_s3_bucket" "state_bucket" {
  bucket = "three-tier-opentofu-state"  # Change this to a globally unique name
  
  tags = {
    Name = "three-tier-opentofu-state-bucket"
  }
  
  lifecycle {
    prevent_destroy = true  # Prevent accidental deletion of state bucket
  }
}

resource "aws_s3_bucket_versioning" "state_bucket_versioning" {
  bucket = aws_s3_bucket.state_bucket.id
  
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state_bucket_encryption" {
  bucket = aws_s3_bucket.state_bucket.id
  
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.state_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "state_bucket_access" {
  bucket = aws_s3_bucket.state_bucket.id
  
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_dynamodb_table" "state_lock" {
  name           = "three-tier-opentofu-state-lock"
  billing_mode   = "PAY_PER_REQUEST"
  hash_key       = "LockID"
  
  attribute {
    name = "LockID"
    type = "S"
  }
  
  tags = {
    Name = "three-tier-opentofu-state-lock"
  }
}

output "state_bucket_name" {
  value       = aws_s3_bucket.state_bucket.bucket
  description = "Name of the S3 bucket for storing OpenTofu state"
}

output "state_bucket_arn" {
  value       = aws_s3_bucket.state_bucket.arn
  description = "ARN of the S3 bucket for storing OpenTofu state"
}

output "dynamodb_table_name" {
  value       = aws_dynamodb_table.state_lock.name
  description = "Name of the DynamoDB table for state locking"
}

output "kms_key_arn" {
  value       = aws_kms_key.state_bucket_key.arn
  description = "ARN of the KMS key for state bucket encryption"
}