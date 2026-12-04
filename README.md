# AWS 3-Tier Infrastructure — OpenTofu

[![OpenTofu](https://img.shields.io/badge/OpenTofu-%3E%3D1.8.0-7B42BC?logo=opentofu&logoColor=white)](https://opentofu.org/)
[![AWS Provider](https://img.shields.io/badge/AWS_Provider-~%3E5.0-FF9900?logo=amazon-aws&logoColor=white)](https://registry.terraform.io/providers/hashicorp/aws/latest)
[![Region](https://img.shields.io/badge/Region-ap--south--1-232F3E?logo=amazon-aws&logoColor=white)](https://aws.amazon.com/about-aws/global-infrastructure/regions_az/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

> A fully modular, production-grade 3-tier AWS infrastructure built with OpenTofu.  
> Two isolated environments (`dev` and `prod`) from the same module code — only scale and resiliency differ.

---

## What This Project Demonstrates

This repository is a reference implementation of cloud infrastructure engineering best practices. It is built to be **readable, secure, and reusable** — not just functional.

**Key engineering decisions made here:**

- **No secrets anywhere in code.** RDS passwords go directly into AWS Secrets Manager via `manage_master_user_password`. EC2 instances retrieve them at runtime with a least-privilege IAM policy scoped to a single secret ARN.
- **No SSH, ever.** Instances are accessed exclusively through AWS Systems Manager Session Manager. No key pairs, no bastion host, no port 22.
- **Security group chaining, not CIDRs.** The app tier only accepts traffic from the ALB security group. The database tier only accepts traffic from the app security group. The data subnet has no default route — it is physically isolated from the internet at the routing layer.
- **IMDSv2 enforced.** All EC2 instances require signed instance metadata requests (`http_tokens = required`), closing a class of SSRF-based credential theft attacks.
- **State is treated as infrastructure.** Remote state lives in an S3 bucket with KMS encryption, versioning, and a DynamoDB lock table — provisioned by a dedicated bootstrap stack before any environment is touched.
- **Environments are not copies.** Dev and prod share identical module code. What differs is the tfvars file: instance size, Multi-AZ, backup retention, deletion protection, NAT count. This prevents environment drift at the structural level.

---

## Architecture

```
  Internet
     │
     │  HTTP :80 / HTTPS :443
     ▼
┌──────────────────────────────────────────────┐
│                   AWS VPC                    │
│                                              │
│  ┌────────────────────────────────────────┐  │
│  │          Public Subnets (×2 AZ)        │  │
│  │                                        │  │
│  │   ┌──────────────────────────────┐     │  │
│  │   │  Application Load Balancer   │     │  │
│  │   │  HTTP → HTTPS redirect       │     │  │
│  │   │  TLS 1.3 policy (prod)       │     │  │
│  │   └──────────────┬───────────────┘     │  │
│  │                  │                     │  │
│  │   NAT Gateway(s) │                     │  │
│  └──────────────────┼─────────────────────┘  │
│                     │ :8080                   │
│  ┌──────────────────▼─────────────────────┐  │
│  │       App Subnets — Private (×2 AZ)    │  │
│  │                                        │  │
│  │   ┌──────────────────────────────┐     │  │
│  │   │    EC2 Auto Scaling Group    │     │  │
│  │   │    Amazon Linux 2023         │     │  │
│  │   │    IMDSv2 · gp3 encrypted    │     │  │
│  │   │    SSM Session Manager only  │     │  │
│  │   └──────────────┬───────────────┘     │  │
│  └──────────────────┼─────────────────────┘  │
│                     │ :3306                   │
│  ┌──────────────────▼─────────────────────┐  │
│  │      Data Subnets — Private (×2 AZ)    │  │
│  │      ✗ No default route (air-gapped)   │  │
│  │                                        │  │
│  │   ┌──────────────────────────────┐     │  │
│  │   │     RDS MySQL 8.0            │     │  │
│  │   │     gp3 · encrypted          │     │  │
│  │   │     Secrets Manager password │     │  │
│  │   │     Multi-AZ (prod)          │     │  │
│  │   └──────────────────────────────┘     │  │
│  └────────────────────────────────────────┘  │
└──────────────────────────────────────────────┘
```

**Traffic is strictly one-directional.** Each security group accepts traffic only from the group directly above it in the stack. Nothing reaches the database except app instances, and nothing reaches app instances except the ALB.

---

## Stack

| Layer | Technology | Notes |
|-------|-----------|-------|
| IaC | OpenTofu >= 1.8.0 | Open-source Terraform fork |
| Cloud | AWS (`ap-south-1`) | Configurable via variable |
| Compute | EC2 ASG + Amazon Linux 2023 | Rolling refresh, ELB health checks |
| Load balancing | Application Load Balancer | TLS 1.3 in prod, HTTP-only in dev |
| Database | RDS MySQL 8.0 | gp3, encrypted, Secrets Manager |
| Networking | VPC, 3-tier subnets, NAT GW | Isolated route tables per tier |
| Access | AWS SSM Session Manager | No SSH, no bastion |
| Secrets | AWS Secrets Manager | Auto-managed RDS password |
| State backend | S3 + DynamoDB + KMS | Versioned, encrypted, locked |

---

## Repository Structure

```
infra/
├── bootstrap/              # S3 state bucket, DynamoDB lock, KMS key — run once
│   └── main.tf
│
├── modules/                # Reusable, single-concern modules
│   ├── network/            # VPC, subnets, IGW, NAT gateways, route tables
│   ├── security/           # Security groups (ALB → app → db chaining)
│   ├── database/           # RDS instance, subnet group, monitoring IAM role
│   ├── web/                # ALB, target group, HTTP/HTTPS listeners
│   └── app/                # Launch template, ASG, IAM role, user_data.sh
│
└── envs/
    ├── dev/                # backend.tf  main.tf  variables.tf  outputs.tf  dev.tfvars
    └── prod/               # backend.tf  main.tf  variables.tf  outputs.tf  prod.tfvars
```

Each module exposes only what the next module needs through outputs. No module contains a provider block. No module reaches outside its own concern.

---

## Dev vs Prod at a Glance

| Setting | dev | prod |
|---------|-----|------|
| VPC CIDR | `10.10.0.0/16` | `10.20.0.0/16` |
| NAT Gateways | 1 shared | 1 per AZ (HA) |
| EC2 instance | `t3.micro` | `t3.medium` |
| ASG capacity | min 1 / max 2 | min 2 / max 6 |
| RDS instance | `db.t3.micro` | `db.t3.medium` |
| RDS storage | 20 GB → 50 GB | 100 GB → 500 GB |
| Multi-AZ | ✗ | ✓ |
| Backup retention | 1 day | 14 days |
| Deletion protection | ✗ | ✓ |
| Final snapshot | Skipped | Created |
| HTTPS | ✗ HTTP only | ✓ ACM + TLS 1.3 |
| State key | `three-tier/dev/…` | `three-tier/prod/…` |

---

## Security Controls

| Control | Implementation |
|---------|---------------|
| No SSH access | No key pairs, no port 22 in any SG, SSM only |
| IMDSv2 required | `http_tokens = "required"` in launch template |
| Encrypted volumes | EBS gp3 `encrypted = true` on all instances |
| Encrypted database | `storage_encrypted = true` on RDS |
| Encrypted state | S3 SSE-KMS, `encrypt = true` in backend |
| No hardcoded secrets | `manage_master_user_password = true` on RDS |
| Least-privilege IAM | EC2 role scoped to `GetSecretValue` on one ARN |
| SG chaining | App SG source = ALB SG; DB SG source = App SG |
| DB air-gapped | Data subnet route table has no `0.0.0.0/0` route |
| Public access blocked | `publicly_accessible = false` on RDS |
| State lock | DynamoDB lock table prevents concurrent applies |

---

## Prerequisites

**Tools**

| Tool | Minimum version | Install |
|------|----------------|---------|
| OpenTofu | 1.8.0 | [opentofu.org/docs/intro/install](https://opentofu.org/docs/intro/install/) |
| AWS CLI | 2.x | [aws.amazon.com/cli](https://aws.amazon.com/cli/) |

**AWS permissions needed**

The principal running `tofu` must be able to manage: EC2, VPC, ALB, Auto Scaling, RDS, IAM, S3, DynamoDB, KMS, SSM Parameter Store, and Secrets Manager.

**Two things to set before first run**

1. **S3 bucket name** — S3 names are globally unique. Pick your own and update it in:
   - `infra/bootstrap/main.tf` (the `aws_s3_bucket` resource)
   - `infra/envs/dev/backend.tf` (the `bucket` field)
   - `infra/envs/prod/backend.tf` (the `bucket` field)

2. **ACM certificate ARN (prod only)** — Request a certificate in `ap-south-1` via AWS Certificate Manager, then replace `REPLACE-ME` in `infra/envs/prod/prod.tfvars`.

---

## Deployment

### 1 — Bootstrap

Creates the shared state infrastructure. Run this once per AWS account.

```bash
cd infra/bootstrap
tofu init
tofu apply
```

The outputs include `state_bucket_name` — confirm it matches what you set in the backend configs.

### 2 — Dev environment

```bash
cd infra/envs/dev
tofu init
tofu plan -var-file=dev.tfvars -out=dev.plan
tofu apply dev.plan
```

### 3 — Verify the health check

```bash
ALB=$(tofu output -raw alb_dns_name)
curl -i "http://${ALB}/health"
# Expected: HTTP/1.1 200 OK
```

### 4 — Prod environment

```bash
cd infra/envs/prod
tofu init
tofu plan -var-file=prod.tfvars -out=prod.plan
# Read the plan carefully, then:
tofu apply prod.plan
```

> Run prod applies through a CI/CD pipeline with a manual approval step — GitHub Actions, GitLab CI, or AWS CodePipeline all work well here.

---

## Accessing Instances

There is no SSH. Use AWS Systems Manager Session Manager.

```bash
# Find instance IDs
aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=myproject-dev-instance" \
            "Name=instance-state-name,Values=running" \
  --query "Reservations[*].Instances[*].InstanceId" \
  --output text

# Open a shell
aws ssm start-session --target <instance-id>
```

The `AmazonSSMManagedInstanceCore` policy is attached to every instance's IAM role automatically.

---

## Outputs

| Output | Description |
|--------|-------------|
| `alb_dns_name` | Point your DNS CNAME record here |
| `db_endpoint` | RDS address for app configuration |
| `db_secret_arn` | Secrets Manager ARN for the RDS password |
| `vpc_id` | VPC ID |
| `asg_name` | Auto Scaling Group name |

```bash
tofu output alb_dns_name
tofu output -raw db_secret_arn   # sensitive — requires -raw flag
```

---

## Deploying Your Application

`modules/app/user_data.sh` ships a minimal Python HTTP server as a placeholder. It listens on port 8080 and returns `200 OK` on `GET /health`. Replace it with your real application:

1. Edit `infra/modules/app/user_data.sh`.
2. Keep `GET /health` returning `200` — the ALB target group health check requires it.
3. The file is a shell template. Use `${db_endpoint}` and `${db_secret_arn}` for OpenTofu-injected values. All other shell variables use `$VARNAME` without braces.
4. `/opt/app/.env` is written on boot with `DB_HOST` and `DB_SECRET_ARN`.

Retrieve the database password from within an instance:

```bash
aws secretsmanager get-secret-value \
  --secret-id "$DB_SECRET_ARN" \
  --query SecretString \
  --output text
```

After updating `user_data.sh`, trigger a rolling replacement:

```bash
aws autoscaling start-instance-refresh \
  --auto-scaling-group-name "$(tofu output -raw asg_name)" \
  --preferences '{"MinHealthyPercentage": 50}'
```

---

## Estimated Monthly Cost (ap-south-1)

| Resource | dev | prod |
|----------|-----|------|
| NAT Gateway | ~$32 ×1 | ~$32 ×2 |
| ALB | ~$18 | ~$18 |
| EC2 (on-demand) | ~$8 (t3.micro ×1) | ~$60 (t3.medium ×2) |
| RDS | ~$25 (db.t3.micro) | ~$130 (db.t3.medium Multi-AZ) |
| **Subtotal** | **~$83/mo** | **~$272/mo** |

NAT Gateways and Multi-AZ RDS are the main fixed costs. Dev uses a single NAT to cut spend during development. For accurate estimates use the [AWS Pricing Calculator](https://calculator.aws/).

---

## Destroying Resources

**Dev**

```bash
cd infra/envs/dev
tofu destroy -var-file=dev.tfvars
```

**Prod** — deletion protection must be lifted first

```bash
# 1. Update prod.tfvars:
#    db_deletion_protection   = false
#    db_skip_final_snapshot   = true

# 2. Apply the config change
cd infra/envs/prod
tofu apply -var-file=prod.tfvars

# 3. Then destroy
tofu destroy -var-file=prod.tfvars
```

**Bootstrap** — destroy this last, after all environments are gone

```bash
# 1. Remove lifecycle { prevent_destroy = true } from bootstrap/main.tf
# 2. Manually delete all object versions in the S3 bucket
# 3. Then:
cd infra/bootstrap
tofu destroy
```

> Destroying the bootstrap stack removes all remote state permanently.

---

## Customisation

**Change region** — update `region` in both tfvars files and the `region` field in both `backend.tf` files before running `tofu init`.

**Add a third AZ** — add it to the `azs` list in the tfvars file. The network module creates one subnet set per entry in the list.

**Add HTTPS to dev** — request an ACM certificate in `ap-south-1` and set `acm_certificate_arn` in `dev.tfvars`.

**Switch to PostgreSQL** — change `engine`, `engine_version` in `modules/database/main.tf` and pass `db_port = 5432` in the security module call in `envs/*/main.tf`.

---

## Troubleshooting

**Health check failing** — The ALB waits up to 300 seconds (the grace period) for instances to become healthy. Check the startup log:

```bash
aws ssm start-session --target <instance-id>
journalctl -u health-server -f
```

**`tofu init` backend error** — The S3 bucket and DynamoDB table must exist before `tofu init` runs. Run the bootstrap step first and confirm the bucket name matches in `backend.tf`.

**State lock stuck** — If a previous run was interrupted, the lock may not have been released:

```bash
tofu force-unlock <lock-id>   # lock ID is in the error message
```

**RDS plan shows password drift** — The `ignore_changes = [password]` lifecycle rule suppresses this. Secrets Manager controls the password; OpenTofu does not touch it after initial creation.

---

## Contributing

```bash
# Format before every commit
tofu fmt -recursive

# Validate before pushing
cd infra/envs/dev && tofu init -backend=false && tofu validate
cd infra/envs/prod && tofu init -backend=false && tofu validate
```

- One PR per concern.
- Test in dev before touching prod.
- Never commit account IDs, real ARNs, or any value that identifies your AWS account.

---

## About

Built as a portfolio reference for production AWS infrastructure engineering. The design choices prioritise security and operational correctness over brevity — every default is intentional.

If you use this as a base for your own infrastructure, the three things you must replace before going to production are:

1. The S3 bucket name in `bootstrap/main.tf` and both `backend.tf` files.
2. The ACM certificate ARN in `prod.tfvars`.
3. The placeholder app in `modules/app/user_data.sh`.

Everything else is ready to deploy.

---

**Connect** · [LinkedIn](https://linkedin.com/in/your-profile) · [Twitter / X](https://x.com/your-handle) · [Portfolio](https://your-website.com)

---

## License

[MIT](LICENSE) — free to use, adapt, and build on.
