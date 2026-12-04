variable "name" {
  type        = string
  description = "Name prefix for all resources"
}

variable "data_subnet_ids" {
  type        = list(string)
  description = "List of data subnet IDs"
}

variable "db_sg_id" {
  type        = string
  description = "ID of the database security group"
}

variable "instance_class" {
  type        = string
  description = "RDS instance class"
  default     = "db.t3.micro"
}

variable "allocated_storage" {
  type        = number
  description = "Initial allocated storage in GB"
  default     = 20
}

variable "max_allocated_storage" {
  type        = number
  description = "Maximum allocated storage for auto-scaling in GB"
  default     = 100
}

variable "multi_az" {
  type        = bool
  description = "Whether to deploy RDS in Multi-AZ configuration"
  default     = false
}

variable "backup_retention_period" {
  type        = number
  description = "Number of days to retain automated backups"
  default     = 7
}

variable "deletion_protection" {
  type        = bool
  description = "Enable deletion protection"
  default     = false
}

variable "skip_final_snapshot" {
  type        = bool
  description = "Skip final snapshot when destroying"
  default     = true
}

variable "engine_version" {
  type        = string
  description = "MySQL engine version"
  default     = "8.0"
}

variable "db_name" {
  type        = string
  description = "Name of the database to create"
  default     = "appdb"
}