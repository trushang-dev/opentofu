variable "region" {
  type        = string
  description = "AWS region"
  default     = "ap-south-1"
}

variable "project" {
  type        = string
  description = "Project name"
  default     = "myproject"
}

variable "env" {
  type        = string
  description = "Environment name (set in tfvars only)"
}

variable "azs" {
  type        = list(string)
  description = "List of availability zones"
  default     = ["ap-south-1a", "ap-south-1b"]
}

variable "vpc_cidr" {
  type        = string
  description = "CIDR block for VPC"
}

variable "single_nat_gateway" {
  type        = bool
  description = "true = one shared NAT gateway (dev); false = one per AZ (prod)"
}

variable "app_port" {
  type        = number
  description = "Port the application listens on"
  default     = 8080
}

variable "app_instance_type" {
  type        = string
  description = "EC2 instance type for app tier"
}

variable "app_min_size" {
  type        = number
  description = "ASG minimum instance count"
}

variable "app_max_size" {
  type        = number
  description = "ASG maximum instance count"
}

variable "app_desired" {
  type        = number
  description = "ASG desired instance count"
}

variable "db_instance_class" {
  type        = string
  description = "RDS instance class"
}

variable "db_allocated_storage" {
  type        = number
  description = "Initial RDS storage (GB)"
}

variable "db_max_allocated_storage" {
  type        = number
  description = "Maximum RDS storage for autoscaling (GB)"
}

variable "db_multi_az" {
  type        = bool
  description = "Enable RDS Multi-AZ"
}

variable "db_backup_retention" {
  type        = number
  description = "RDS automated backup retention in days"
}

variable "db_deletion_protection" {
  type        = bool
  description = "Enable RDS deletion protection"
}

variable "db_skip_final_snapshot" {
  type        = bool
  description = "Skip final RDS snapshot on destroy"
}

variable "alb_deletion_protection" {
  type        = bool
  description = "Enable ALB deletion protection"
}

variable "acm_certificate_arn" {
  type        = string
  description = "ACM certificate ARN for HTTPS. Use \"\" for HTTP only."
  default     = ""

  validation {
    condition     = var.acm_certificate_arn == "" || startswith(var.acm_certificate_arn, "arn:aws:acm:")
    error_message = "Use \"\" (HTTP only) or a real ACM certificate ARN."
  }
}
