# Backend and provider configuration for prod environment
# Note: Replace the bucket name with your actual state bucket created by bootstrap

terraform {
  required_version = ">= 1.8.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket         = "three-tier-opentofu-state" # Replace with your bucket name from bootstrap output
    key            = "three-tier/prod/terraform.tfstate"
    region         = "ap-south-1"
    encrypt        = true
    kms_key_id     = "alias/three-tier-state-bucket-key"
    dynamodb_table = "three-tier-opentofu-state-lock"
    use_lockfile   = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = var.project
      Environment = var.env
      ManagedBy   = "opentofu"
    }
  }
}
