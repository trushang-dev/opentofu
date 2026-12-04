# AGENTS.md — 3-Tier AWS Infrastructure with OpenTofu

Reference document for agents or contributors working on this repository.
The repo is a simple, public portfolio project — do not over-engineer.

---

## 1. Goal and architecture

- **Web tier:** public ALB in public subnets.
- **App tier:** EC2 Auto Scaling Group in private app subnets, reachable from ALB only.
- **Data tier:** RDS MySQL 8.4 in private data subnets, reachable from the app tier only. No internet route.
- 2 Availability Zones, region `ap-south-1` (configurable via variable).
- Traffic: Internet → ALB (80/443) → App (8080) → RDS (3306). No other paths.

---

## 2. Hard rules

1. Use `tofu`, never `terraform`, in all commands, docs, and CI.
2. `required_version = ">= 1.10.0"`, AWS provider `~> 5.0`.
3. Never hardcode secrets or account-specific values. RDS uses `manage_master_user_password = true`.
4. **Never run `tofu apply` or `tofu destroy`.** Allowed: `tofu fmt -recursive`, `tofu init -backend=false`, `tofu validate`.
5. No wildcard IAM (`Action: "*"` or `Resource: "*"`).
6. Encrypt EBS, RDS storage. IMDSv2 required on EC2 (`http_tokens = "required"`).
7. Security groups reference other SGs as sources — no CIDR rules on app or DB tiers.
8. No SSH, no key pairs. Use SSM Session Manager.
9. Tag via provider `default_tags` (Project, Environment, ManagedBy).
10. `tofu fmt -recursive` and `tofu validate` must pass before commit.
11. One concern per module. No provider blocks inside modules.
12. tfvars are the single source of truth for env-specific values. Variables in `envs/*/variables.tf` have no defaults for env-specific settings.

---

## 3. Repository layout

```
infra/
├── bootstrap/              # S3 state bucket — run once
│   └── main.tf
├── modules/
│   ├── network/            main.tf  variables.tf  outputs.tf
│   ├── security/           main.tf  variables.tf  outputs.tf
│   ├── database/           main.tf  variables.tf  outputs.tf
│   ├── web/                main.tf  variables.tf  outputs.tf
│   └── app/                main.tf  variables.tf  outputs.tf  user_data.sh
└── envs/
    ├── dev/    backend.tf  versions.tf  providers.tf  main.tf  variables.tf  outputs.tf  dev.tfvars
    └── prod/   backend.tf  versions.tf  providers.tf  main.tf  variables.tf  outputs.tf  prod.tfvars
```

`.terraform.lock.hcl` is committed in bootstrap and both envs.

---

## 4. State backend

- S3 backend, `encrypt = true`, `use_lockfile = true` (native OpenTofu S3 locking — no DynamoDB table).
- State keys: `three-tier/dev/terraform.tfstate` and `three-tier/prod/terraform.tfstate`.
- Bootstrap creates the S3 bucket with AES256 SSE, versioning, public access block, and a TLS-only bucket policy.
- Bucket name is a required variable (`state_bucket_name`) with no default — set it at apply time.

---

## 5. Module specifications

### network
Inputs: `name`, `vpc_cidr`, `azs`, `single_nat_gateway`.  
Subnet CIDRs (no overlap): public `cidrsubnet(vpc_cidr, 8, i)`, app `cidrsubnet(vpc_cidr, 8, 10+i)`, data `cidrsubnet(vpc_cidr, 8, 20+i)`.  
NAT gateways: 1 if `single_nat_gateway`, else one per AZ. `depends_on = [aws_internet_gateway.main]` on NAT GW.  
Data subnets have no default route.

### security
Inputs: `name`, `vpc_id`, `app_port` (default 8080), `db_port` (default 3306).  
SGs: ALB (ingress 80+443 from 0.0.0.0/0), app (ingress app_port from ALB SG), db (ingress db_port from app SG).

### database
Inputs: `name`, `data_subnet_ids`, `db_sg_id`, `instance_class`, `allocated_storage`, `max_allocated_storage`, `multi_az`, `backup_retention_period`, `deletion_protection`, `skip_final_snapshot`, `engine_version` (default "8.4"), `db_name` (default "appdb").  
No Performance Insights, no enhanced monitoring. `manage_master_user_password = true`.

### web
Inputs: `name`, `vpc_id`, `public_subnet_ids`, `alb_sg_id`, `app_port` (default 8080), `health_check_path` (default "/health"), `acm_certificate_arn` (default ""), `deletion_protection` (default false).  
`drop_invalid_header_fields = true`. HTTP:80 forwards or redirects based on cert. HTTPS:443 uses `ELBSecurityPolicy-TLS13-1-2-2021-06` (TLS 1.2/1.3).

### app
Inputs: `name`, `app_subnet_ids`, `app_sg_id`, `target_group_arn`, `instance_type`, `min_size`, `max_size`, `desired_capacity`, `db_endpoint`, `db_secret_arn`, `tags` (map, default {}).  
AMI from SSM. IAM role: `AmazonSSMManagedInstanceCore` + inline policy `secretsmanager:GetSecretValue` on `db_secret_arn` only.  
Launch template: IMDSv2 required, gp3 encrypted root. ASG `version = aws_launch_template.main.latest_version` (not `$Latest`). Rolling instance refresh, 50% min healthy.

---

## 6. Environment roots

- `backend.tf` — backend block only (bucket = `CHANGE-ME-state-bucket`).
- `versions.tf` — `terraform {}` with required_version and required_providers.
- `providers.tf` — `provider "aws"` with region and default_tags.
- `variables.tf` — all variables. No defaults on env-specific vars. ACM ARN validated with `startswith("arn:aws:acm:")`.
- `main.tf` — `locals { name }` and module calls. `app_port` passed to both security and web modules.
- `outputs.tf` — `alb_dns_name`, `db_endpoint`, `db_secret_arn`, `vpc_id`, `asg_name`. No `sensitive = true`.
- `*.tfvars` — sole source of env-specific values.

---

## 7. What to do after any module change

```bash
cd infra && tofu fmt -recursive
cd envs/dev  && tofu init -backend=false && tofu validate
cd ../prod   && tofu init -backend=false && tofu validate
```

---

## 8. What agents must NOT do

- Run `tofu apply` or `tofu destroy`.
- Add new modules or new abstractions.
- Re-add DynamoDB locking, KMS keys, Performance Insights, enhanced monitoring, or bastion hosts.
- Hardcode account IDs, real ARNs, or secret values.
- Add `sensitive = true` to outputs without a specific reason.
