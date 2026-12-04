# 3-Tier AWS Infrastructure with OpenTofu

Production-grade, modular 3-tier AWS infrastructure managed with [OpenTofu](https://opentofu.org/). Two fully isolated environments — **dev** and **prod** — deployed from the same module code, differing only in scale, resiliency, and cost.

> **Toolchain:** OpenTofu (`tofu`) >= 1.8.0 · AWS Provider ~> 5.0 · Region: `ap-south-1`

---

## Architecture

```
                        ┌─────────────────────────────────────┐
                        │              AWS VPC                │
   Internet             │                                     │
      │                 │  ┌──────────────────────────────┐  │
      │  Port 80/443    │  │        Public Subnets        │  │
      └────────────────►│  │   ALB (Application Load      │  │
                        │  │       Balancer)               │  │
                        │  └──────────────┬───────────────┘  │
                        │                 │ Port 8080         │
                        │  ┌──────────────▼───────────────┐  │
                        │  │       App Subnets (Private)  │  │
                        │  │   EC2 Auto Scaling Group     │  │
                        │  │   Amazon Linux 2023          │  │
                        │  └──────────────┬───────────────┘  │
                        │                 │ Port 3306         │
                        │  ┌──────────────▼───────────────┐  │
                        │  │      Data Subnets (Private)  │  │
                        │  │   RDS MySQL 8.0              │  │
                        │  │   No internet route          │  │
                        │  └──────────────────────────────┘  │
                        └─────────────────────────────────────┘
```

**Traffic flow:** Internet → ALB (80/443) → EC2 App tier (8080) → RDS MySQL (3306). No other paths are open.

### Components

| Layer | Resource | Details |
|-------|----------|---------|
| Web | Application Load Balancer | Public subnets, HTTP→HTTPS redirect in prod |
| App | EC2 Auto Scaling Group | Private app subnets, Amazon Linux 2023, IMDSv2 |
| Data | RDS MySQL 8.0 | Private data subnets, no internet route |
| Network | VPC + Subnets + NAT | 2 AZs, 3 subnet tiers, isolated route tables |
| Security | Security Groups | SG-to-SG references, no CIDR-based app/DB rules |
| IAM | Roles + Policies | SSM Session Manager, least-privilege Secrets Manager |
| Secrets | AWS Secrets Manager | RDS master password managed automatically |
| State | S3 + DynamoDB + KMS | Encrypted, versioned, locked |

---

## Repository Layout

```
infra/
├── README.md
├── bootstrap/              # Run once: creates S3 state bucket + DynamoDB lock table
│   └── main.tf
├── modules/
│   ├── network/            # VPC, subnets, IGW, NAT gateways, route tables
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── security/           # Security groups (ALB, app, database)
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── database/           # RDS MySQL, subnet group, enhanced monitoring IAM
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── web/                # ALB, target group, HTTP/HTTPS listeners
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── app/                # Launch template, ASG, IAM role + profile, user_data
│       ├── main.tf
│       ├── variables.tf
│       ├── outputs.tf
│       └── user_data.sh
└── envs/
    ├── dev/                # Development environment (smaller, single NAT, HTTP only)
    │   ├── backend.tf
    │   ├── main.tf
    │   ├── variables.tf
    │   ├── outputs.tf
    │   └── dev.tfvars
    └── prod/               # Production environment (HA, Multi-AZ, HTTPS, deletion protection)
        ├── backend.tf
        ├── main.tf
        ├── variables.tf
        ├── outputs.tf
        └── prod.tfvars
```

---

## Dev vs Prod

| Setting | dev | prod |
|---------|-----|------|
| VPC CIDR | `10.10.0.0/16` | `10.20.0.0/16` |
| NAT Gateways | 1 (shared) | 2 (one per AZ) |
| EC2 instance type | `t3.micro` | `t3.medium` |
| ASG min / max / desired | 1 / 2 / 1 | 2 / 6 / 2 |
| RDS instance class | `db.t3.micro` | `db.t3.medium` |
| RDS storage | 20 GB → 50 GB | 100 GB → 500 GB |
| RDS Multi-AZ | No | Yes |
| Backup retention | 1 day | 14 days |
| Deletion protection | Off | On |
| Final snapshot | Skipped | Created |
| HTTPS | No (HTTP only) | Yes (ACM certificate) |
| State key | `three-tier/dev/terraform.tfstate` | `three-tier/prod/terraform.tfstate` |

---

## Security Design

- **No SSH, no key pairs.** Use [AWS Systems Manager Session Manager](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager.html) to access instances.
- **IMDSv2 enforced** on all EC2 instances (`http_tokens = "required"`).
- **Encrypted at rest:** EBS volumes (gp3), RDS storage, S3 state bucket (KMS).
- **RDS password** is never written anywhere — `manage_master_user_password = true` stores it directly in Secrets Manager.
- **Least-privilege IAM:** EC2 instances can only call `secretsmanager:GetSecretValue` on their specific secret ARN.
- **Security group chaining:** The app SG allows traffic only from the ALB SG; the DB SG allows traffic only from the app SG. No CIDR rules on the app or data tiers.
- **Data tier is fully air-gapped from the internet:** the data subnet route table has no default route.

---

## Prerequisites

### Tools

| Tool | Version | Install |
|------|---------|---------|
| OpenTofu | >= 1.8.0 | [opentofu.org/docs/intro/install](https://opentofu.org/docs/intro/install/) |
| AWS CLI | >= 2.x | [aws.amazon.com/cli](https://aws.amazon.com/cli/) |
| Git | any | system package manager |

### AWS Permissions

The IAM user or role running `tofu` needs permissions to manage: VPC, EC2, ALB, Auto Scaling, RDS, IAM, S3, DynamoDB, KMS, SSM, and Secrets Manager.

### Before You Start

1. **Choose a unique S3 bucket name** for state storage. S3 bucket names are globally unique. Edit the two places marked `# Replace with your bucket name from bootstrap output` in `envs/dev/backend.tf` and `envs/prod/backend.tf`, and also in `bootstrap/main.tf`.

2. **ACM certificate (prod only).** Request or import a certificate in `ap-south-1` via AWS Certificate Manager. Replace `REPLACE-ME` in `envs/prod/prod.tfvars` with the real ARN before deploying prod.

---

## Deployment

### Step 1 — Bootstrap (run once per AWS account)

Creates the S3 bucket, DynamoDB lock table, and KMS key used by all environment backends.

```bash
cd infra/bootstrap
tofu init
tofu apply
```

Note the `state_bucket_name` output and update `backend.tf` in both envs if you changed the bucket name.

### Step 2 — Deploy dev

```bash
cd infra/envs/dev
tofu init
tofu plan -var-file=dev.tfvars -out=dev.plan
tofu apply dev.plan
```

### Step 3 — Verify dev

```bash
# Get the ALB DNS name
ALB=$(tofu output -raw alb_dns_name)

# Health check should return HTTP 200
curl -i "http://${ALB}/health"
```

Expected response:

```
HTTP/1.1 200 OK
...
OK
```

### Step 4 — Deploy prod

```bash
cd infra/envs/prod
tofu init
tofu plan -var-file=prod.tfvars -out=prod.plan
# Review the plan output carefully before applying
tofu apply prod.plan
```

> **Recommendation:** Run `tofu apply` for prod through a CI/CD pipeline with a manual approval gate (GitHub Actions, GitLab CI, etc.).

---

## Accessing Instances (No SSH)

All instances are accessible via SSM Session Manager — no bastion host, no key pairs, no open port 22.

```bash
# List running instances
aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=myproject-dev-instance" \
  --query "Reservations[*].Instances[*].InstanceId" \
  --output text

# Start a session
aws ssm start-session --target <instance-id>
```

The IAM role on each instance already includes `AmazonSSMManagedInstanceCore`.

---

## Outputs

After `tofu apply` each environment exposes:

| Output | Description |
|--------|-------------|
| `alb_dns_name` | ALB DNS name — point your domain's CNAME here |
| `db_endpoint` | RDS hostname for internal app configuration |
| `db_secret_arn` | Secrets Manager ARN containing the RDS password |
| `vpc_id` | VPC ID |
| `asg_name` | Auto Scaling Group name |

```bash
tofu output alb_dns_name
tofu output db_secret_arn   # marked sensitive, use -raw to print
```

---

## Replacing the Placeholder Application

`modules/app/user_data.sh` deploys a minimal Python HTTP server that answers `GET /health` with `200 OK`. Replace it with your real application before going to production:

1. Edit `infra/modules/app/user_data.sh` with your install + start logic.
2. Keep the `/health` endpoint returning `200` — the ALB health check depends on it.
3. The file is a shell template: use `${db_endpoint}` and `${db_secret_arn}` to inject values. All other `$VARIABLE` references use shell syntax.
4. The `.env` file at `/opt/app/.env` already contains `DB_HOST` and `DB_SECRET_ARN` on boot.

To fetch the database password at runtime from within the instance:

```bash
aws secretsmanager get-secret-value \
  --secret-id "$DB_SECRET_ARN" \
  --query SecretString \
  --output text
```

---

## Scaling

The ASG uses ELB health checks and rolling instance refresh (50% minimum healthy). To trigger a rolling replacement after a `user_data.sh` change:

```bash
aws autoscaling start-instance-refresh \
  --auto-scaling-group-name "$(tofu output -raw asg_name)" \
  --preferences '{"MinHealthyPercentage": 50}'
```

---

## Cost Notes

### Main fixed costs (ap-south-1, approximate)

| Resource | dev/month | prod/month |
|----------|-----------|------------|
| NAT Gateway | ~$32 (×1) | ~$32 (×2) |
| ALB | ~$18 | ~$18 |
| RDS db.t3.micro | ~$25 | — |
| RDS db.t3.medium Multi-AZ | — | ~$130 |
| EC2 t3.micro (1 instance) | ~$8 | — |
| EC2 t3.medium (2 instances) | — | ~$60 |

**NAT Gateways and Multi-AZ RDS are the dominant fixed costs.** Dev uses a single shared NAT gateway to keep costs low. Prod uses one per AZ for fault isolation.

> Actual costs depend on data transfer volume, storage I/O, and backup retention. Use the [AWS Pricing Calculator](https://calculator.aws/) for exact estimates.

---

## Destroying Environments

### Destroy dev

```bash
cd infra/envs/dev
tofu destroy -var-file=dev.tfvars
```

### Destroy prod

Prod has `deletion_protection = true` on RDS and a final snapshot is created automatically. To destroy:

1. Set `db_deletion_protection = false` and `db_skip_final_snapshot = true` in `prod.tfvars`.
2. Run `tofu apply -var-file=prod.tfvars` to apply those changes first.
3. Then run `tofu destroy -var-file=prod.tfvars`.

### Destroy bootstrap (last step)

The bootstrap S3 bucket has `prevent_destroy = true`. To remove it:

1. Remove the `lifecycle { prevent_destroy = true }` block from `bootstrap/main.tf`.
2. Manually empty the S3 bucket (versioned objects must be deleted too).
3. Run `tofu destroy` from `infra/bootstrap/`.

> **Warning:** Destroying bootstrap deletes all remote state. Only do this after all environments are destroyed.

---

## Customisation

### Change region

Update `region` in both `dev.tfvars` and `prod.tfvars`, and update the `region` field in both `backend.tf` files. The backend region must be set before `tofu init`.

### Add a third AZ

Add a third AZ to the `azs` list in the tfvars file. The network module creates one subnet set per entry in `azs`, so no module changes are needed.

### Add HTTPS to dev

Request an ACM certificate in `ap-south-1`, then set `acm_certificate_arn` in `dev.tfvars` to the certificate ARN.

### Change the database engine

The database module uses `engine = "mysql"` hardcoded. To use PostgreSQL, edit `modules/database/main.tf` and change `engine`, `engine_version`, and update `db_port` in the security module call (default is 3306; PostgreSQL uses 5432).

---

## Troubleshooting

**Health check failing after deploy**

The ALB waits for instances to pass the health check before routing traffic. The grace period is 300 seconds. Check instance startup logs via SSM:

```bash
aws ssm start-session --target <instance-id>
journalctl -u health-server -f
```

**`tofu init` fails with backend error**

The bootstrap step must run successfully before initialising any environment. Confirm the S3 bucket and DynamoDB table exist and the bucket name in `backend.tf` matches.

**RDS password rotation**

The password is managed entirely by Secrets Manager. After automatic rotation, running `tofu plan` will show no drift — the `ignore_changes = [password]` lifecycle rule prevents OpenTofu from touching it.

**State lock not released**

If a previous run was interrupted:

```bash
tofu force-unlock <lock-id>
```

The lock ID is printed in the error message.

---

## Contributing

1. Work in a feature branch.
2. Run `tofu fmt -recursive` before committing.
3. Test all changes in dev before merging.
4. Never commit real AWS account IDs, ARNs with account IDs, or secret values.
5. Keep modules single-concern: one module, one AWS component grouping.

---

## License

MIT
