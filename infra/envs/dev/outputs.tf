output "alb_dns_name" {
  value       = module.web.alb_dns_name
  description = "ALB DNS name — point your CNAME here"
}

output "db_endpoint" {
  value       = module.database.endpoint
  description = "RDS endpoint address"
}

output "db_secret_arn" {
  value       = module.database.secret_arn
  description = "Secrets Manager ARN for the RDS master password"
}

output "vpc_id" {
  value       = module.network.vpc_id
  description = "VPC ID"
}

output "asg_name" {
  value       = module.app.asg_name
  description = "Auto Scaling Group name"
}
