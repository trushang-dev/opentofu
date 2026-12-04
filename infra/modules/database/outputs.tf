output "endpoint" {
  value       = aws_db_instance.main.address
  description = "RDS endpoint address"
}

output "port" {
  value       = aws_db_instance.main.port
  description = "RDS port"
}

output "secret_arn" {
  value       = aws_db_instance.main.master_user_secret[0].secret_arn
  description = "ARN of the master user secret in Secrets Manager"
}

output "db_name" {
  value       = aws_db_instance.main.db_name
  description = "Database name"
}

output "db_instance_id" {
  value       = aws_db_instance.main.id
  description = "RDS instance ID"
}