output "alb_dns_name" {
  value       = module.web.alb_dns_name
  description = "DNS name of the Application Load Balancer"
}

output "db_endpoint" {
  value       = module.database.endpoint
  description = "RDS endpoint address"
}

output "db_secret_arn" {
  value       = module.database.secret_arn
  description = "ARN of the database secret in Secrets Manager"
  sensitive   = true
}

output "vpc_id" {
  value       = module.network.vpc_id
  description = "ID of the VPC"
}

output "asg_name" {
  value       = module.app.asg_name
  description = "Name of the Auto Scaling Group"
}

output "db_instance_id" {
  value       = module.database.db_instance_id
  description = "RDS instance ID"
}