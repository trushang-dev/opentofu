# Production environment variables

region  = "ap-south-1"
project = "myproject"
env     = "prod"

vpc_cidr           = "10.20.0.0/16"
azs                = ["ap-south-1a", "ap-south-1b"]
single_nat_gateway = false # One NAT per AZ for high availability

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

# Note: Replace with actual ACM certificate ARN
acm_certificate_arn = "REPLACE-ME"