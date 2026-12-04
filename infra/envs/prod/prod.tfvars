region  = "ap-south-1"
project = "myproject"
env     = "prod"

azs                = ["ap-south-1a", "ap-south-1b"]
vpc_cidr           = "10.20.0.0/16"
single_nat_gateway = false

app_port          = 8080
app_instance_type = "t3.medium"
app_min_size      = 2
app_max_size      = 6
app_desired       = 2

db_instance_class        = "db.t3.medium"
db_allocated_storage     = 100
db_max_allocated_storage = 500
db_multi_az              = true
db_backup_retention      = 14
db_deletion_protection   = true
db_skip_final_snapshot   = false

alb_deletion_protection = true

# set a real ACM ARN (arn:aws:acm:ap-south-1:...) to enable HTTPS
acm_certificate_arn = ""
