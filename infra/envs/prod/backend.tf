# Remote state backend for prod.
# Set bucket to the value of state_bucket_name from bootstrap output.

terraform {
  backend "s3" {
    bucket       = "CHANGE-ME-state-bucket" # copy from: tofu output -raw state_bucket_name (in bootstrap/)
    key          = "three-tier/prod/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true
  }
}
