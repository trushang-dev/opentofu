output "asg_name" {
  value       = aws_autoscaling_group.main.name
  description = "Name of the Auto Scaling Group"
}

output "role_arn" {
  value       = aws_iam_role.app.arn
  description = "ARN of the IAM role for app instances"
}

output "launch_template_id" {
  value       = aws_launch_template.main.id
  description = "ID of the launch template"
}

output "instance_profile_arn" {
  value       = aws_iam_instance_profile.app.arn
  description = "ARN of the IAM instance profile"
}