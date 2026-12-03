variable "name" {
  type        = string
  description = "Name prefix for all resources"
}

variable "vpc_id" {
  type        = string
  description = "ID of the VPC"
}

variable "app_port" {
  type        = number
  description = "Port for application instances"
  default     = 8080
}

variable "db_port" {
  type        = number
  description = "Port for database"
  default     = 3306
}