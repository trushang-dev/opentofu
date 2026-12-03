output "alb_sg_id" {
  value       = aws_security_group.alb.id
  description = "ID of the ALB security group"
}

output "app_sg_id" {
  value       = aws_security_group.app.id
  description = "ID of the app security group"
}

output "db_sg_id" {
  value       = aws_security_group.db.id
  description = "ID of the database security group"
}