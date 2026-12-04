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
  description = "Environment name"
  default     = "prod"
}

variable "vpc_cidr" {
  type        = string
  description = "CIDR block for VPC"
  default     = "10.10.0.0/16"
}

variable "azs" {
  type        = list(string)
  description = "List of availability zones"
  default     = ["ap-south-1a", "ap-south-1b"]
}

variable "single_nat_gateway" {
  type        = bool
  description = "Use single NAT gateway (true) or one per AZ (false)"
  default     = true
}

variable "app_instance_type" {
  type        = string
  description = "EC2 instance type for app tier"
  default     = "t3.micro"
}

variable "app_min_size" {
  type        = number
  description = "Minimum number of instances in ASG"
  default     = 1
}

variable "app_max_size" {
  type        = number
  description = "Maximum number of instances in ASG"
  default     = 2
}

variable "app_desired" {
  type        = number
  description = "Desired number of instances in ASG"
  default     = 1
}

variable "db_instance_class" {
  type        = string
  description = "RDS instance class"
  default     = "db.t3.micro"
}

variable "db_allocated_storage" {
  type        = number
  description = "Initial allocated storage for RDS (GB)"
  default     = 20
}

variable "db_max_allocated_storage" {
  type        = number
  description = "Maximum allocated storage for RDS auto-scaling (GB)"
  default     = 50
}

variable "db_multi_az" {
  type        = bool
  description = "Enable Multi-AZ for RDS"
  default     = false
}

variable "db_backup_retention" {
  type        = number
  description = "Number of days to retain automated backups"
  default     = 1
}

variable "db_deletion_protection" {
  type        = bool
  description = "Enable deletion protection for RDS"
  default     = false
}

variable "db_skip_final_snapshot" {
  type        = bool
  description = "Skip final snapshot when destroying RDS"
  default     = true
}

variable "acm_certificate_arn" {
  type        = string
  description = "ARN of ACM certificate for HTTPS (empty for HTTP only)"
  default     = ""
}