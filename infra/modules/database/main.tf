# Database module: Creates RDS MySQL instance with security best practices

resource "aws_db_subnet_group" "main" {
  name        = "${var.name}-db-subnet-group"
  description = "Subnet group for RDS instance"
  subnet_ids  = var.data_subnet_ids

  tags = {
    Name = "${var.name}-db-subnet-group"
  }
}

resource "aws_db_instance" "main" {
  identifier = "${var.name}-db"

  engine         = "mysql"
  engine_version = var.engine_version

  instance_class    = var.instance_class
  allocated_storage = var.allocated_storage

  # Auto-scaling storage
  max_allocated_storage = var.max_allocated_storage

  # Database configuration
  db_name  = var.db_name
  username = "admin"

  # Security and networking
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [var.db_sg_id]
  publicly_accessible    = false

  # Storage
  storage_type          = "gp3"
  storage_encrypted     = true
  copy_tags_to_snapshot = true

  # Multi-AZ configuration
  multi_az = var.multi_az

  # Backup and maintenance
  backup_retention_period = var.backup_retention_period
  backup_window           = "03:00-04:00"
  maintenance_window      = "sun:04:00-sun:05:00"

  # Security
  manage_master_user_password = true # Store password in Secrets Manager
  deletion_protection         = var.deletion_protection

  # Snapshot configuration
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.name}-final-snapshot"

  # Performance
  performance_insights_enabled          = true
  performance_insights_retention_period = 7

  # Monitoring
  monitoring_interval = 60
  monitoring_role_arn = aws_iam_role.rds_monitoring.arn

  tags = {
    Name = "${var.name}-db"
  }

  lifecycle {
    ignore_changes = [
      password # Managed by Secrets Manager via manage_master_user_password
    ]
  }
}

# IAM role for enhanced monitoring
resource "aws_iam_role" "rds_monitoring" {
  name = "${var.name}-rds-monitoring-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "monitoring.rds.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.name}-rds-monitoring-role"
  }
}

resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  role       = aws_iam_role.rds_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}