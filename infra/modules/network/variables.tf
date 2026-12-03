variable "name" {
  type        = string
  description = "Name prefix for all resources"
}

variable "vpc_cidr" {
  type        = string
  description = "CIDR block for the VPC"
  default     = "10.0.0.0/16"
}

variable "azs" {
  type        = list(string)
  description = "List of availability zones"
  default     = ["ap-south-1a", "ap-south-1b"]
}

variable "single_nat_gateway" {
  type        = bool
  description = "Whether to use a single NAT gateway for all AZs (true) or one per AZ (false)"
  default     = false
}