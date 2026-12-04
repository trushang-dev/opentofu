# App module: Creates EC2 Auto Scaling Group, IAM roles, and launch template

# Get latest Amazon Linux 2023 AMI
data "aws_ssm_parameter" "amazon_linux_2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# IAM role for EC2 instances
resource "aws_iam_role" "app" {
  name = "${var.name}-app-role"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
  
  tags = {
    Name = "${var.name}-app-role"
  }
}

# Attach SSM managed policy
resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Inline policy for Secrets Manager access to DB password
resource "aws_iam_policy" "secrets_access" {
  name        = "${var.name}-secrets-access"
  description = "Allow EC2 to read database secret"
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Effect   = "Allow"
        Resource = [var.db_secret_arn]
      }
    ]
  })
  
  tags = {
    Name = "${var.name}-secrets-access"
  }
}

resource "aws_iam_role_policy_attachment" "secrets_access" {
  role       = aws_iam_role.app.name
  policy_arn = aws_iam_policy.secrets_access.arn
}

# IAM instance profile
resource "aws_iam_instance_profile" "app" {
  name = "${var.name}-app-profile"
  role = aws_iam_role.app.name
  
  tags = {
    Name = "${var.name}-app-profile"
  }
}

# Launch template
resource "aws_launch_template" "main" {
  name          = "${var.name}-lt"
  instance_type = var.instance_type
  image_id      = data.aws_ssm_parameter.amazon_linux_2023.value
  
  iam_instance_profile {
    name = aws_iam_instance_profile.app.name
  }
  
  network_interfaces {
    associate_public_ip_address = false
    delete_on_termination       = true
    security_groups             = [var.app_sg_id]
  }
  
  block_device_mappings {
    device_name = "/dev/xvda"
    
    ebs {
      volume_size = 20
      volume_type = "gp3"
      encrypted   = true
    }
  }
  
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"  # IMDSv2 required
    http_put_response_hop_limit = 2
    instance_metadata_tags      = "enabled"
  }
  
  user_data = base64encode(templatefile("${path.module}/user_data.sh", {
    db_endpoint = var.db_endpoint
    db_secret_arn = var.db_secret_arn
  }))
  
  tag_specifications {
    resource_type = "instance"
    
    tags = {
      Name = "${var.name}-instance"
    }
  }
  
  tag_specifications {
    resource_type = "volume"
    
    tags = {
      Name = "${var.name}-volume"
    }
  }
  
  tags = {
    Name = "${var.name}-lt"
  }
}

# Auto Scaling Group
resource "aws_autoscaling_group" "main" {
  name                = "${var.name}-asg"
  vpc_zone_identifier = var.app_subnet_ids
  
  min_size         = var.min_size
  max_size         = var.max_size
  desired_capacity = var.desired_capacity
  
  target_group_arns = [var.target_group_arn]
  
  launch_template {
    id      = aws_launch_template.main.id
    version = "$Latest"
  }
  
  health_check_type         = "ELB"
  health_check_grace_period = 300
  
  instance_refresh {
    strategy = "Rolling"
    
    preferences {
      min_healthy_percentage = 50
    }
  }
  
  tag {
    key                 = "Name"
    value               = "${var.name}-instance"
    propagate_at_launch = true
  }
  
  tag {
    key                 = "Environment"
    value               = "app"
    propagate_at_launch = true
  }
}