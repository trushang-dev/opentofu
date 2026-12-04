# AWS 3-Tier Infrastructure — OpenTofu

[![OpenTofu](https://img.shields.io/badge/OpenTofu-%3E%3D1.10.0-7B42BC?logo=opentofu&logoColor=white)](https://opentofu.org/)
[![AWS Provider](https://img.shields.io/badge/AWS_Provider-~%3E5.0-FF9900?logo=amazon-aws&logoColor=white)](https://registry.terraform.io/providers/hashicorp/aws/latest)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

Modular 3-tier AWS infrastructure using [OpenTofu](https://opentofu.org/). Two environments (`dev` and `prod`) share the same modules; only the tfvars differ.

```
Internet → ALB (80/443) → EC2 Auto Scaling Group (8080) → RDS MySQL 8.4 (3306)
           public subnets    private app subnets              private data subnets
```

---

## What you must change before deploying

| File | What to set |
|------|-------------|
| `infra/envs/dev/backend.tf` | Replace `CHANGE-ME-state-bucket` with the bucket name from bootstrap output |
| `infra/envs/prod/backend.tf` | Same |
| `infra/envs/prod/prod.tfvars` | Set `acm_certificate_arn` to a real ACM ARN to enable HTTPS |
| `infra/modules/app/user_data.sh` | Replace the placeholder Python server with your application |

---

## Quick start

### 1 — Bootstrap (once per AWS account)

```bash
cd infra/bootstrap
tofu init
tofu apply -var="state_bucket_name=<your-unique-bucket-name>"
```

Copy the `state_bucket_name` output into `bucket = ...` in both `infra/envs/*/backend.tf`.

### 2 — Dev

```bash
cd infra/envs/dev
tofu init
tofu plan -var-file=dev.tfvars -out=dev.plan
tofu apply dev.plan
```

### 3 — Verify

```bash
curl -i "http://$(tofu output -raw alb_dns_name)/health"
# expect: HTTP/1.1 200 OK
```

### 4 — Prod

```bash
cd infra/envs/prod
tofu init
tofu plan -var-file=prod.tfvars -out=prod.plan
tofu apply prod.plan   # review plan carefully; run via CI with approval gate
```

---

## Dev vs prod

| Setting | dev | prod |
|---------|-----|------|
| VPC CIDR | 10.10.0.0/16 | 10.20.0.0/16 |
| NAT Gateways | 1 shared | 1 per AZ |
| EC2 | t3.micro, min 1 / max 2 | t3.medium, min 2 / max 6 |
| RDS | db.t3.micro, 20 GB | db.t3.medium, 100 GB |
| Multi-AZ | No | Yes |
| Backup retention | 1 day | 14 days |
| Deletion protection | Off | On |
| HTTPS | HTTP only | Requires ACM cert |

---

## Approximate monthly cost (ap-south-1)

| Resource | dev | prod |
|----------|-----|------|
| NAT Gateway | ~$32 ×1 | ~$32 ×2 |
| ALB | ~$18 | ~$18 |
| EC2 | ~$8 (t3.micro ×1) | ~$60 (t3.medium ×2) |
| RDS | ~$25 (db.t3.micro) | ~$130 (db.t3.medium Multi-AZ) |
| **Total** | **~$83** | **~$272** |

Estimates exclude public IPv4 charges, storage I/O, and data transfer. NAT pricing varies by region. Use the [AWS Pricing Calculator](https://calculator.aws/) for exact figures.

---

## Accessing instances

No SSH. Use [SSM Session Manager](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager.html):

```bash
# find instance IDs
aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=myproject-dev-instance" \
            "Name=instance-state-name,Values=running" \
  --query "Reservations[*].Instances[*].InstanceId" --output text

aws ssm start-session --target <instance-id>
```

---

## Destroying

**Dev**
```bash
cd infra/envs/dev && tofu destroy -var-file=dev.tfvars
```

**Prod** — disable deletion protection first
```bash
# in prod.tfvars: set db_deletion_protection = false, db_skip_final_snapshot = true
tofu apply -var-file=prod.tfvars   # apply the config change
tofu destroy -var-file=prod.tfvars
```

**Bootstrap** — destroy this last, after all environments are gone
```bash
# 1. Remove lifecycle { prevent_destroy = true } from bootstrap/main.tf
# 2. Empty the S3 bucket (including all versions)
# 3. tofu destroy -var="state_bucket_name=<your-bucket-name>"
```

---

## Repository layout

```
infra/
├── bootstrap/          # S3 state bucket — run once
├── modules/
│   ├── network/        # VPC, subnets, NAT gateways, route tables
│   ├── security/       # Security groups (ALB → app → db)
│   ├── database/       # RDS MySQL
│   ├── web/            # ALB, target group, listeners
│   └── app/            # Launch template, ASG, IAM, user_data.sh
└── envs/
    ├── dev/            # backend.tf  versions.tf  providers.tf  main.tf  variables.tf  outputs.tf  dev.tfvars
    └── prod/           # same files, prod.tfvars
```

---

**Built by [Trushang Suthar](https://www.linkedin.com/in/trushang-suthar/)**  
[MIT License](LICENSE)
