[![OpenTofu](https://img.shields.io/badge/OpenTofu-%3E%3D1.10.0-7B42BC?logo=opentofu&logoColor=white)](https://opentofu.org/)
[![AWS Provider](https://img.shields.io/badge/AWS_Provider-~%3E5.0-FF9900?logo=amazon-aws&logoColor=white)](https://registry.terraform.io/providers/hashicorp/aws/latest)
[![Validate](https://github.com/YOUR-USERNAME/YOUR-REPO/actions/workflows/validate.yml/badge.svg)](https://github.com/YOUR-USERNAME/YOUR-REPO/actions/workflows/validate.yml)

> **Replace `YOUR-USERNAME/YOUR-REPO` in the CI badge above with your actual GitHub repository path.**

# AWS 3-Tier Infrastructure — OpenTofu

## Project Overview

This repository provisions a 3-tier AWS infrastructure using [OpenTofu](https://opentofu.org/) (open-source Terraform fork). It is intended as a starting point for small-scale projects and as a portfolio reference for modular, production-aligned IaC patterns.

Two environments (`dev` and `prod`) share the same five modules; only the backend state key and `.tfvars` values differ between them. The placeholder application serves `/health` on port 8080 so the ALB health check passes immediately — you replace it with your real workload.

---

## Key Features

- **Modular OpenTofu** — five single-concern modules: network, security, database, web, app
- **3-tier AWS architecture** — ALB (public) → EC2 Auto Scaling Group (private app) → RDS MySQL 8.4 (private data)
- **Dev and prod environments** — isolated VPCs, separate state files, environment-specific sizing
- **VPC and networking** — 2 AZs, public/app/data subnet sets, NAT gateways (1 in dev, per-AZ in prod)
- **Application Load Balancer** — HTTP:80 forward (dev) or HTTP→HTTPS redirect (prod with ACM cert)
- **EC2 Auto Scaling Group** — rolling instance refresh, ELB health checks, IMDSv2 enforced
- **RDS MySQL 8.4** — encrypted gp3 storage, Secrets Manager for credentials, no public access
- **IAM and security groups** — least-privilege IAM, SG chaining (no CIDR rules on app/DB tiers), SSM Session Manager only (no SSH)
- **S3 remote state** — AES256 encryption, versioning, native S3 locking (`use_lockfile = true`)
- **GitHub Actions CI** — format check and `tofu validate` for bootstrap, dev, and prod on every push

---

## Architecture

```
Internet → ALB (port 80/443) → EC2 Auto Scaling Group (port 8080) → RDS MySQL 8.4 (port 3306)
           public subnets         private app subnets                  private data subnets
                                                                        (no internet route)
```

```mermaid
graph TD
    Internet --> ALB
    ALB -->|port 8080| ASG[EC2 Auto Scaling Group]
    ASG -->|port 3306| RDS[RDS MySQL 8.4]
    ALB -.->|public subnets| VPC
    ASG -.->|private app subnets| VPC
    RDS -.->|private data subnets - no internet| VPC
```

Traffic is restricted by security group chaining: ALB accepts 80/443 from anywhere; app instances accept 8080 from the ALB SG only; RDS accepts 3306 from the app SG only.

---

## Repository Structure

```
infra/
├── bootstrap/              # S3 state bucket — run once per AWS account
│   └── main.tf             # Bucket with versioning, AES256 SSE, TLS-only policy
├── modules/
│   ├── network/            # VPC, IGW, public/app/data subnets, NAT GWs, route tables
│   ├── security/           # ALB, app, and DB security groups
│   ├── database/           # RDS MySQL subnet group and instance
│   ├── web/                # ALB, target group, HTTP/HTTPS listeners
│   └── app/                # IAM role, launch template, Auto Scaling Group, user_data.sh
└── envs/
    ├── dev/                # backend.tf  versions.tf  providers.tf  main.tf  variables.tf  outputs.tf  dev.tfvars
    └── prod/               # same files, prod.tfvars
```

Each environment folder contains `backend.tf` (S3 state key), `versions.tf` (required_version + provider pin), `providers.tf` (AWS provider with `default_tags`), `main.tf` (module calls), `variables.tf`, `outputs.tf`, and a `.tfvars` file.

---

## Prerequisites

| Tool | Minimum version |
|------|----------------|
| [OpenTofu](https://opentofu.org/docs/intro/install/) | 1.10.0 |
| [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) | 2.x |
| AWS account | — |
| AWS credentials with IAM, EC2, RDS, S3, Secrets Manager permissions | — |

---

## Getting Started

**1. Clone the repository**

```bash
git clone https://github.com/YOUR-USERNAME/YOUR-REPO.git
cd YOUR-REPO
```

**2. Configure AWS credentials**

```bash
aws configure
# or export AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, AWS_DEFAULT_REGION
```

**3. Bootstrap — create the S3 state bucket (once per AWS account)**

```bash
cd infra/bootstrap
tofu init
tofu apply -var="state_bucket_name=YOUR-UNIQUE-BUCKET-NAME"
```

Copy the `state_bucket_name` output value for the next step.

**4. Update the backend bucket name in both env folders**

In `infra/envs/dev/backend.tf` and `infra/envs/prod/backend.tf`, replace `CHANGE-ME-state-bucket` with the bucket name from step 3.

**5. Deploy dev**

```bash
cd infra/envs/dev
tofu init
tofu plan -var-file=dev.tfvars -out=dev.plan
tofu apply dev.plan
```

**6. Verify the health endpoint**

```bash
curl -i "http://$(tofu output -raw alb_dns_name)/health"
# Expected: HTTP/1.1 200 OK
```

The ALB DNS name takes a minute or two to propagate and for instances to pass health checks.

**7. Deploy prod**

Before deploying prod, set `acm_certificate_arn` in `infra/envs/prod/prod.tfvars` to a valid ACM certificate ARN (the prod ALB is otherwise HTTP-only just like dev — HTTPS listeners require a cert).

```bash
cd infra/envs/prod
tofu init
tofu plan -var-file=prod.tfvars -out=prod.plan
# Review the plan carefully, then apply — ideally via CI with an approval gate
tofu apply prod.plan
```

---

## Environment Configuration

| Variable | dev | prod |
|----------|-----|------|
| `vpc_cidr` | 10.10.0.0/16 | 10.20.0.0/16 |
| `single_nat_gateway` | `true` (1 shared) | `false` (1 per AZ) |
| `app_instance_type` | t3.micro | t3.medium |
| `app_min_size` / `max` / `desired` | 1 / 2 / 1 | 2 / 6 / 2 |
| `db_instance_class` | db.t3.micro | db.t3.medium |
| `db_allocated_storage` / `max` | 20 GB / 50 GB | 100 GB / 500 GB |
| `db_multi_az` | `false` | `true` |
| `db_backup_retention` | 1 day | 14 days |
| `db_deletion_protection` | `false` | `true` |
| `db_skip_final_snapshot` | `true` | `false` |
| `alb_deletion_protection` | `false` | `true` |
| `acm_certificate_arn` | `""` (HTTP only) | set to real ACM ARN |

Both environments use `region = "ap-south-1"`, `azs = ["ap-south-1a", "ap-south-1b"]`, `project = "myproject"`.

---

## Remote State Management

State is stored in S3, configured in `infra/envs/*/backend.tf`:

```hcl
terraform {
  backend "s3" {
    bucket       = "YOUR-BUCKET-NAME"
    key          = "three-tier/dev/terraform.tfstate"   # prod uses three-tier/prod/...
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true   # native OpenTofu S3 locking — no DynamoDB table required
  }
}
```

The bootstrap stack creates the S3 bucket with AES256 server-side encryption, versioning enabled, full public access block, and a bucket policy that denies any non-TLS request. The bucket has `lifecycle { prevent_destroy = true }` — you must remove this before destroying bootstrap.

`.terraform.lock.hcl` files are committed to git (the `.gitignore` does not exclude them). `.terraform/` provider cache directories are excluded.

---

## Security Considerations

Controls implemented in this repository:

- **No SSH access** — instances have no key pair. Use [SSM Session Manager](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager.html) to access them.
- **IMDSv2 enforced** — `http_tokens = "required"` in the launch template; `http_put_response_hop_limit = 2` for container workloads.
- **Encrypted storage** — EBS root volumes are gp3 with `encrypted = true`; RDS uses `storage_encrypted = true`.
- **Database credentials via Secrets Manager** — `manage_master_user_password = true`; no password is ever written to state or code.
- **Security group chaining** — app SG allows inbound only from the ALB SG; DB SG allows inbound only from the app SG. No CIDR-based rules on the app or DB tiers.
- **No public database access** — `publicly_accessible = false` and the data subnets have no default route.
- **Least-privilege IAM** — the EC2 role has `AmazonSSMManagedInstanceCore` (AWS-managed) plus an inline policy permitting `secretsmanager:GetSecretValue` on the specific DB secret ARN only.
- **ALB hardening** — `drop_invalid_header_fields = true`; HTTPS listener (when enabled) uses `ELBSecurityPolicy-TLS13-1-2-2021-06`.
- **Provider default_tags** — every resource receives `Project`, `Environment`, and `ManagedBy` tags.

---

## Cost Considerations

These are **illustrative estimates only, not guaranteed**. Actual costs depend on traffic, storage I/O, and AWS pricing changes.

| Resource | dev (~USD/mo) | prod (~USD/mo) |
|----------|---------------|----------------|
| NAT Gateway | ~$32 ×1 | ~$32 ×2 |
| ALB | ~$18 | ~$18 |
| EC2 (on-demand) | ~$8 (t3.micro ×1) | ~$60 (t3.medium ×2) |
| RDS | ~$25 (db.t3.micro) | ~$130 (db.t3.medium Multi-AZ) |
| **Total** | **~$83** | **~$272** |

Estimates exclude public IPv4 address charges (~$3.65/mo per address), storage I/O, Secrets Manager API calls, and cross-AZ data transfer. NAT Gateway pricing varies by region. Use the [AWS Pricing Calculator](https://calculator.aws/) for exact figures.

The two largest fixed costs are NAT gateways and Multi-AZ RDS. Dev saves ~$32/mo by using a single shared NAT gateway.

---

## Useful Commands

```bash
# Format all HCL files
cd infra && tofu fmt -recursive

# Validate without a backend (no AWS credentials needed)
cd infra/envs/dev  && tofu init -backend=false && tofu validate
cd infra/envs/prod && tofu init -backend=false && tofu validate

# Plan (requires AWS credentials and a real backend bucket)
cd infra/envs/dev
tofu init
tofu plan -var-file=dev.tfvars -out=dev.plan

# Apply (after reviewing the plan)
tofu apply dev.plan

# View outputs after apply
tofu output
tofu output -raw alb_dns_name

# Access an instance via SSM (no SSH)
aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=myproject-dev-instance" \
            "Name=instance-state-name,Values=running" \
  --query "Reservations[*].Instances[*].InstanceId" --output text
aws ssm start-session --target <instance-id>
```

---

## Cleanup

**Destroy dev**

```bash
cd infra/envs/dev
tofu destroy -var-file=dev.tfvars
```

**Destroy prod**

Prod has `db_deletion_protection = true` and `alb_deletion_protection = true`. Disable both before destroying:

```bash
# In prod.tfvars, set:
#   db_deletion_protection  = false
#   db_skip_final_snapshot  = true  (or keep false and wait for the snapshot)
#   alb_deletion_protection = false

cd infra/envs/prod
tofu apply -var-file=prod.tfvars   # apply the protection changes first
tofu destroy -var-file=prod.tfvars
```

**Destroy bootstrap**

Do this last, after all environments are gone and the S3 bucket is empty.

```bash
# 1. Remove lifecycle { prevent_destroy = true } from infra/bootstrap/main.tf
# 2. Empty the S3 bucket (including all object versions):
#    aws s3 rm s3://YOUR-BUCKET-NAME --recursive
#    aws s3api delete-objects ... (for versioned objects)
# 3. Then destroy:
cd infra/bootstrap
tofu destroy -var="state_bucket_name=YOUR-BUCKET-NAME"
```

---

## Limitations and Important Notes

- **Starter template** — this repository demonstrates infrastructure patterns. It is not a turnkey production system. Review every resource and variable before deploying to a real environment.
- **Placeholder application** — `user_data.sh` runs a minimal Python HTTP server that answers `/health` with 200 OK. It does **not** connect to MySQL. Replace it with your real application before use.
- **HTTPS requires an ACM certificate** — prod is HTTP-only until you set `acm_certificate_arn` in `prod.tfvars` to a valid `arn:aws:acm:...` ARN. Issue or import a certificate in ACM first.
- **State bucket name must be globally unique** — S3 bucket names are unique across all AWS accounts. Choose a name that won't conflict.
- **Review costs and security before deploying** — NAT gateways and Multi-AZ RDS incur fixed costs even at zero traffic. The IAM and SG posture here is a baseline; your environment may require additional controls.
- **`use_lockfile = true`** requires OpenTofu ≥ 1.10.0. The lock file is stored as `<key>.tflock` in the same S3 bucket.

---

## Future Improvements

- **HTTPS automation** — automate ACM certificate issuance with `aws_acm_certificate` + Route 53 DNS validation and wire the ARN into the web module.
- **CloudWatch alarms** — add CPU, memory, and RDS connection alarms with SNS notification.
- **Custom app deployment guide** — document how to build an AMI with Packer or use CodeDeploy to replace the `user_data.sh` placeholder.
- **Optional WAF** — add an `aws_wafv2_web_acl` association on the ALB for the prod environment.

---

## License

[MIT License](LICENSE) © 2026 [Trushang Suthar](https://www.linkedin.com/in/trushang-suthar/)
