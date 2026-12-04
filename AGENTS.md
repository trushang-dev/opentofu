# AGENTS.md: 3-Tier AWS Infrastructure with OpenTofu

You are an infrastructure engineer agent. Generate a complete, modular, production-grade
3-tier AWS infrastructure using **OpenTofu** (CLI: `tofu`, HCL, AWS provider) with two
environments: `dev` and `prod`. Follow this file exactly. If something is ambiguous, pick the
safer option, state the assumption in a comment or in `README.md`, and continue.

## 1. Goal and architecture

- **Web tier:** public Application Load Balancer (ALB) in public subnets.
- **App tier:** EC2 Auto Scaling Group in private app subnets (behind the ALB only).
- **Data tier:** RDS MySQL in private data subnets (reachable from the app tier only).
- 2 Availability Zones, region `ap-south-1` (configurable via variable).
- Traffic flow: Internet -> ALB (80/443) -> App (8080) -> RDS (3306). No other paths.

## 2. Hard rules

1. Use `tofu`, never `terraform`, in all commands, docs, and CI snippets.
2. Pin versions: `required_version = ">= 1.8.0"`, AWS provider `~> 5.0`.
3. **Never hardcode secrets**, passwords, or account-specific keys. RDS uses
   `manage_master_user_password = true` (Secrets Manager).
4. **Never run `tofu apply` or `tofu destroy`.** You may run `init`, `fmt`, `validate`, and `plan`
   only if AWS credentials are present. Otherwise run `init -backend=false` and `validate`.
5. No wildcard IAM (`Action: "*"` or `Resource: "*"`) except where AWS requires it.
6. Encrypt everything: EBS, RDS, S3 state bucket. IMDSv2 required on EC2.
7. Security groups reference other security groups as sources (not CIDRs) for app and DB tiers.
8. No SSH, no bastion, no key pairs. Use SSM Session Manager.
9. Tag everything via provider `default_tags` (Project, Environment, ManagedBy).
10. Code must be formatted (`tofu fmt -recursive`) and pass `tofu validate`.
11. One concern per module. Modules take inputs and expose outputs only. No provider blocks
    inside modules.
12. Environment folders contain the same code. Only `backend.tf` state key and the `.tfvars`
    differ.

## 3. Repository layout (create exactly this)

```text
infra/
├── README.md
├── bootstrap/                  # S3 state bucket, run once
│   └── main.tf
├── modules/
│   ├── network/   main.tf variables.tf outputs.tf
│   ├── security/  main.tf variables.tf outputs.tf
│   ├── database/  main.tf variables.tf outputs.tf
│   ├── web/       main.tf variables.tf outputs.tf
│   └── app/       main.tf variables.tf outputs.tf user_data.sh
└── envs/
    ├── dev/   backend.tf main.tf variables.tf outputs.tf dev.tfvars
    └── prod/  backend.tf main.tf variables.tf outputs.tf prod.tfvars
```

Also create a root `.gitignore` ignoring `.terraform/`, `*.tfstate*`, `*.plan`, `*.tfplan`,
`crash.log`. Do **not** ignore `.terraform.lock.hcl`.

## 4. Module specifications

### 4.1 `modules/network`
- Inputs: `name`, `vpc_cidr`, `azs` (list), `single_nat_gateway` (bool).
- Resources: VPC (DNS support and hostnames on), IGW, 3 subnet sets (public, app, data) one per AZ
  using `cidrsubnet(var.vpc_cidr, 8, index)` with offsets 0, 10, 20; EIPs and NAT gateways
  (`1` if `single_nat_gateway` else one per AZ, placed in public subnets); route tables:
  public -> IGW, app (one per AZ) -> NAT (same AZ in prod, NAT 0 in dev), data -> **no internet
  route**; all associations.
- Outputs: `vpc_id`, `public_subnet_ids`, `app_subnet_ids`, `data_subnet_ids`.

### 4.2 `modules/security`
- Inputs: `name`, `vpc_id`, `app_port` (default 8080), `db_port` (default 3306).
- Security groups: `alb` (ingress 80 and 443 from 0.0.0.0/0), `app` (ingress `app_port` from the
  ALB SG only), `db` (ingress `db_port` from the app SG only). Full egress on `alb` and `app`.
- Outputs: `alb_sg_id`, `app_sg_id`, `db_sg_id`.

### 4.3 `modules/database`
- Inputs: `name`, `data_subnet_ids`, `db_sg_id`, `instance_class`, `allocated_storage`,
  `max_allocated_storage`, `multi_az`, `backup_retention_period`, `deletion_protection`,
  `skip_final_snapshot`, `engine_version` (default "8.0"), `db_name` (default "appdb").
- Resources: `aws_db_subnet_group`; `aws_db_instance` (mysql, gp3, `storage_encrypted = true`,
  `publicly_accessible = false`, `manage_master_user_password = true`, username `admin`,
  `final_snapshot_identifier = null` when skipping, `copy_tags_to_snapshot = true`).
- Outputs: `endpoint` (address), `port`, `secret_arn` (`master_user_secret[0].secret_arn`).

### 4.4 `modules/web`
- Inputs: `name`, `vpc_id`, `public_subnet_ids`, `alb_sg_id`, `app_port` (8080),
  `health_check_path` ("/health"), `acm_certificate_arn` (default "").
- Resources: ALB, target group (HTTP on `app_port`, health check path, matcher 200).
  Listeners via `count`: if certificate is empty -> HTTP:80 forward; else HTTP:80 redirect (301)
  to HTTPS and HTTPS:443 forward with policy `ELBSecurityPolicy-TLS13-1-2-2021-06`.
- Outputs: `alb_dns_name`, `alb_zone_id`, `target_group_arn`.

### 4.5 `modules/app`
- Inputs: `name`, `app_subnet_ids`, `app_sg_id`, `target_group_arn`, `instance_type`,
  `min_size`, `max_size`, `desired_capacity`, `db_endpoint`, `db_secret_arn`.
- Resources: AMI from SSM parameter
  `/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64`; IAM role with
  `AmazonSSMManagedInstanceCore` plus an inline policy allowing only
  `secretsmanager:GetSecretValue` on `db_secret_arn`; instance profile; launch template
  (IMDSv2 required, encrypted gp3 root volume, templated `user_data.sh`); ASG with
  `health_check_type = "ELB"`, `target_group_arns`, `instance_refresh` (Rolling, 50% min healthy).
- `user_data.sh`: placeholder service on port 8080 (python http.server) serving `/health`
  returning 200, writing `DB_HOST` to `/opt/app/.env`. Use `$VAR` without braces except
  template variables, which use `${db_endpoint}`.
- Outputs: `asg_name`, `role_arn`.

## 5. Environment roots (`envs/dev`, `envs/prod`)

- `backend.tf`: S3 backend (`encrypt = true`, `use_lockfile = true`), state key
  `three-tier/<env>/terraform.tfstate`, plus the AWS provider with `default_tags`.
- `variables.tf`: region, project, env, vpc_cidr, azs, single_nat_gateway, app_instance_type,
  app_min_size, app_max_size, app_desired, db_instance_class, db_allocated_storage,
  db_max_allocated_storage, db_multi_az, db_backup_retention, db_deletion_protection,
  db_skip_final_snapshot, acm_certificate_arn (default "").
- `main.tf`: `locals { name = "${var.project}-${var.env}" }` and module calls in order:
  network -> security -> database -> web -> app, wired through module outputs.
- `outputs.tf`: `alb_dns_name`, `db_endpoint`, `db_secret_arn`.

### Values

| Variable | dev | prod |
|---|---|---|
| vpc_cidr | 10.10.0.0/16 | 10.20.0.0/16 |
| single_nat_gateway | true | false |
| app_instance_type | t3.micro | t3.medium |
| app min / max / desired | 1 / 2 / 1 | 2 / 6 / 2 |
| db_instance_class | db.t3.micro | db.t3.medium |
| db_allocated_storage / max | 20 / 50 | 100 / 500 |
| db_multi_az | false | true |
| db_backup_retention | 1 | 14 |
| db_deletion_protection | false | true |
| db_skip_final_snapshot | true | false |
| acm_certificate_arn | "" (HTTP only) | placeholder ARN with `REPLACE-ME` |

Common: `region = "ap-south-1"`, `azs = ["ap-south-1a", "ap-south-1b"]`, `project = "myproject"`.

## 6. Bootstrap

`bootstrap/main.tf` creates the state bucket with versioning, KMS server-side encryption, and a
full public access block. Add `lifecycle { prevent_destroy = true }` on the bucket. State for the
bootstrap stack stays local.

## 7. Workflow for you (the agent)

1. Read this file fully. Create the layout from section 3.
2. Implement modules in order: network, security, database, web, app.
3. Implement `envs/dev`, then copy to `envs/prod` and change only the state key and tfvars.
4. Write `README.md` with: architecture summary, prerequisites, deploy commands, dev vs prod table,
   cost notes (NAT gateways and Multi-AZ RDS are the main fixed costs), and how to destroy dev.
5. Validate each module and env:
   `tofu fmt -recursive && tofu init -backend=false && tofu validate`
6. Fix every validation error before finishing. Do not leave TODOs inside resource code.
7. Finish with a short summary: files created, assumptions made, and what the human must supply
   (ACM certificate ARN, real state bucket name, real app deployment in `user_data.sh`).

## 8. Definition of done

- [ ] All files in section 3 exist and are formatted.
- [ ] `tofu validate` passes in `envs/dev` and `envs/prod`.
- [ ] No secrets, account IDs (other than clearly marked placeholders), or `*.tfstate` committed.
- [ ] RDS is not publicly accessible, has no internet route, and accepts traffic from the app SG only.
- [ ] Dev uses smaller EC2 and RDS than prod, and prod has Multi-AZ RDS with deletion protection.
- [ ] README documents deploy order: bootstrap -> dev -> verify `/health` -> prod.

## 9. Deploy commands (for the README, run by a human)

```bash
cd infra/bootstrap && tofu init && tofu apply
cd ../envs/dev
tofu init && tofu plan -var-file=dev.tfvars -out=dev.plan
tofu apply dev.plan
curl -i "http://$(tofu output -raw alb_dns_name)/health"   # expect HTTP 200
cd ../prod
tofu init && tofu plan -var-file=prod.tfvars -out=prod.plan   # review, then apply via CI approval
```