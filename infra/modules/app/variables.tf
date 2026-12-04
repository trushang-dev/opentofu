variable "name" {
  type        = string
  description = "Name prefix for all resources"
}

variable "app_subnet_ids" {
  type        = list(string)
  description = "List of app subnet IDs"
}

variable "app_sg_id" {
  type        = string
  description = "ID of the app security group"
}

variable "target_group_arn" {
  type        = string
  description = "ARN of the target group"
}

variable "instance_type" {
  type        = string
  description = "EC2 instance type"
  default     = "t3.micro"
}

variable "min_size" {
  type        = number
  description = "Minimum number of instances in ASG"
  default     = 1

  validation {
    condition     = var.min_size >= 0
    error_message = "min_size must be >= 0."
  }
}

variable "max_size" {
  type        = number
  description = "Maximum number of instances in ASG"
  default     = 2

  validation {
    condition     = var.max_size >= 1
    error_message = "max_size must be >= 1."
  }
}

variable "desired_capacity" {
  type        = number
  description = "Desired number of instances in ASG"
  default     = 1

  validation {
    condition     = var.desired_capacity >= 0
    error_message = "desired_capacity must be >= 0."
  }
}

# Note: cross-variable validation (e.g. max_size >= min_size, desired_capacity <= max_size)
# is not supported in OpenTofu/Terraform variable blocks. AWS will reject invalid combinations
# at apply time.

variable "db_endpoint" {
  type        = string
  description = "RDS endpoint address"
}

variable "db_secret_arn" {
  type        = string
  description = "ARN of the database secret in Secrets Manager"
}

variable "tags" {
  type        = map(string)
  description = "Additional tags applied to instance and volume tag_specifications"
  default     = {}
}