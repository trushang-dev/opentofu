# Database module: RDS MySQL instance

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

  instance_class        = var.instance_class
  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage

  db_name  = var.db_name
  username = "admin"

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [var.db_sg_id]
  publicly_accessible    = false

  storage_type          = "gp3"
  storage_encrypted     = true
  copy_tags_to_snapshot = true

  multi_az = var.multi_az

  backup_retention_period = var.backup_retention_period
  backup_window           = "03:00-04:00"
  maintenance_window      = "sun:04:00-sun:05:00"

  manage_master_user_password = true
  deletion_protection         = var.deletion_protection

  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.name}-final-snapshot"

  tags = {
    Name = "${var.name}-db"
  }
}
