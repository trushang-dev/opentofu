variable "name" {
  type        = string
  description = "Name prefix for all resources"
}

variable "vpc_id" {
  type        = string
  description = "ID of the VPC"
}

variable "public_subnet_ids" {
  type        = list(string)
  description = "List of public subnet IDs"
}

variable "alb_sg_id" {
  type        = string
  description = "ID of the ALB security group"
}

variable "app_port" {
  type        = number
  description = "Port for application instances"
  default     = 8080
}

variable "health_check_path" {
  type        = string
  description = "Path for ALB health checks"
  default     = "/health"
}

variable "acm_certificate_arn" {
  type        = string
  description = "ARN of the ACM certificate for HTTPS (empty for HTTP only)"
  default     = ""
}

variable "deletion_protection" {
  type        = bool
  description = "Enable ALB deletion protection"
  default     = false
}