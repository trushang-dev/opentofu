locals {
  name = "${var.project}-${var.env}"
}

module "network" {
  source = "../../modules/network"

  name               = local.name
  vpc_cidr           = var.vpc_cidr
  azs                = var.azs
  single_nat_gateway = var.single_nat_gateway
}

module "security" {
  source = "../../modules/security"

  name     = local.name
  vpc_id   = module.network.vpc_id
  app_port = var.app_port
  db_port  = 3306
}

module "database" {
  source = "../../modules/database"

  name                    = local.name
  data_subnet_ids         = module.network.data_subnet_ids
  db_sg_id                = module.security.db_sg_id
  instance_class          = var.db_instance_class
  allocated_storage       = var.db_allocated_storage
  max_allocated_storage   = var.db_max_allocated_storage
  multi_az                = var.db_multi_az
  backup_retention_period = var.db_backup_retention
  deletion_protection     = var.db_deletion_protection
  skip_final_snapshot     = var.db_skip_final_snapshot
}

module "web" {
  source = "../../modules/web"

  name                = local.name
  vpc_id              = module.network.vpc_id
  public_subnet_ids   = module.network.public_subnet_ids
  alb_sg_id           = module.security.alb_sg_id
  app_port            = var.app_port
  acm_certificate_arn = var.acm_certificate_arn
  deletion_protection = var.alb_deletion_protection
}

module "app" {
  source = "../../modules/app"

  name             = local.name
  app_subnet_ids   = module.network.app_subnet_ids
  app_sg_id        = module.security.app_sg_id
  target_group_arn = module.web.target_group_arn
  instance_type    = var.app_instance_type
  min_size         = var.app_min_size
  max_size         = var.app_max_size
  desired_capacity = var.app_desired
  db_endpoint      = module.database.endpoint
  db_secret_arn    = module.database.secret_arn
  tags = {
    Project     = var.project
    Environment = var.env
  }
}
