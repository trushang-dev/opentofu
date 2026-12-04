region  = "ap-south-1"
project = "myproject"
env     = "dev"

azs                = ["ap-south-1a", "ap-south-1b"]
vpc_cidr           = "10.10.0.0/16"
single_nat_gateway = true

app_port          = 8080
app_instance_type = "t3.micro"
app_min_size      = 1
app_max_size      = 2
app_desired       = 1

db_instance_class        = "db.t3.micro"
db_allocated_storage     = 20
db_max_allocated_storage = 50
db_multi_az              = false
db_backup_retention      = 1
db_deletion_protection   = false
db_skip_final_snapshot   = true

alb_deletion_protection = false

# HTTP only — set a real ACM ARN to enable HTTPS
acm_certificate_arn = ""
