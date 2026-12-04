# Web module: Creates Application Load Balancer and target group

resource "aws_lb" "main" {
  name               = "${var.name}-alb"
  internal           = false
  load_balancer_type = "application"
  
  security_groups = [var.alb_sg_id]
  subnets         = var.public_subnet_ids
  
  enable_deletion_protection = true
  
  tags = {
    Name = "${var.name}-alb"
  }
}

resource "aws_lb_target_group" "main" {
  name        = "${var.name}-tg"
  port        = var.app_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "instance"
  
  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    path                = var.health_check_path
    matcher             = "200"
  }
  
  tags = {
    Name = "${var.name}-tg"
  }
}

# HTTP listener (always present)
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"
  
  # If we have an ACM certificate, redirect HTTP to HTTPS
  # If not, forward directly to target group
  dynamic "default_action" {
    for_each = var.acm_certificate_arn != "" ? [1] : []
    
    content {
      type = "redirect"
      
      redirect {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
  }
  
  dynamic "default_action" {
    for_each = var.acm_certificate_arn == "" ? [1] : []
    
    content {
      type = "forward"
      target_group_arn = aws_lb_target_group.main.arn
    }
  }
}

# HTTPS listener (only if ACM certificate is provided)
resource "aws_lb_listener" "https" {
  count = var.acm_certificate_arn != "" ? 1 : 0
  
  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.acm_certificate_arn
  
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
}