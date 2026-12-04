# 3-Tier AWS Infrastructure with OpenTofu

This project deploys a production-grade 3-tier AWS infrastructure using **OpenTofu** with two environments: `dev` and `prod`. The architecture follows AWS best practices for security, scalability, and high availability.

## Architecture Overview

```
Internet
    │
    ▼
Application Load Balancer (ALB)
    │  [Ports 80/443]
    ▼
Auto Scaling Group (EC2 Instances)
    │  [Port 8080]
    ▼
RDS MySQL Database
    │  [Port 3306]
    └─▶ No internet access
```

### Components

1. **Web Tier**: Public-facing Application Load Balancer in public subnets
2. **App Tier**: EC2 instances in private app subnets behind the ALB
3. **Data Tier**: RDS MySQL database in private data subnets
4. **Network**: VPC with public, app, and data subnets across 2 availability zones
5. **Security**: Security groups with least-privilege access, IAM roles with SSM access

## Prerequisites

### Tools
- [OpenTofu](https://opentofu.org/) >= 1.8.0 (CLI: `tofu`)
- AWS CLI configured with appropriate credentials
- Git

### AWS Requirements
- AWS account with permissions to create resources
- ACM certificate for HTTPS in production (optional for dev)

## Repository Structure

```
infra/
├── README.md (this file)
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

## Environment Comparison

| Component | Development | Production |
|-----------|-------------|------------|
| **VPC CIDR** | 10.10.0.0/16 | 10.20.0.0/16 |
| **NAT Gateways** | Single | One per AZ |
| **EC2 Instance** | t3.micro | t3.medium |
| **ASG Size** | 1-2 instances | 2-6 instances |
| **RDS Instance** | db.t3.micro | db.t3.medium |
| **RDS Storage** | 20-50 GB | 100-500 GB |
| **Multi-AZ RDS** | No | Yes |
| **Backup Retention** | 1 day | 14 days |
| **Deletion Protection** | Disabled | Enabled |
| **Final Snapshot** | Skipped | Created |
| **HTTPS** | HTTP only | HTTPS with ACM cert |

## Security Features

- **No SSH access**: Use AWS Systems Manager Session Manager
- **IMDSv2 required**: Enhanced instance metadata service security
- **Encryption at rest**: All EBS volumes and RDS storage encrypted
- **Secrets management**: RDS passwords stored in AWS Secrets Manager
- **Least privilege IAM**: EC2 instances only have access to needed resources
- **Security group references**: Security groups reference other SGs, not CIDRs
- **No internet for data tier**: Database subnets have no internet route

## Deployment Workflow

### 1. Bootstrap (Run Once)
```bash
cd infra/bootstrap
tofu init
tofu apply
```

### 2. Development Environment
```bash
cd infra/envs/dev
tofu init
tofu plan -var-file=dev.tfvars -out=dev.plan
tofu apply dev.plan
```

### 3. Verify Deployment
```bash
# Get the ALB DNS name
ALB_DNS=$(tofu output -raw alb_dns_name)
curl -i "http://${ALB_DNS}/health"  # Should return HTTP 200
```

### 4. Production Environment
```bash
cd infra/envs/prod
tofu init
tofu plan -var-file=prod.tfvars -out=prod.plan
# Review the plan carefully
tofu apply prod.plan  # Typically run via CI/CD with approval
```

## Cost Considerations

### Fixed Costs (Monthly)
- **NAT Gateways**: ~$32/month each (significant cost in dev)
- **Application Load Balancer**: ~$18/month
- **RDS Multi-AZ**: ~2x single-AZ cost

### Variable Costs
- EC2 instances (t3.micro to t3.medium)
- RDS storage (20-500 GB)
- Data transfer

### Cost Optimization
- Use single NAT gateway in dev environment
- Consider t3.small for dev if t3.micro is insufficient
- Monitor and adjust ASG scaling policies
- Use CloudWatch alarms for cost alerts

## Destroying Resources

### Destroy Dev Environment (When Needed)
```bash
cd infra/envs/dev
tofu destroy -var-file=dev.tfvars
```

### Destroy Production Environment
```bash
cd infra/envs/prod
# Update prod.tfvars to set db_skip_final_snapshot = true first
tofu destroy -var-file=prod.tfvars
```

**⚠️ Warning**: The bootstrap resources (S3 bucket, DynamoDB table) have `prevent_destroy = true`. To remove them, you must first remove this lifecycle block.

## Customization

### Application Deployment
The current `user_data.sh` script deploys a simple Python HTTP server for health checks. To deploy your actual application:

1. Update `infra/modules/app/user_data.sh` with your application deployment logic
2. Ensure your application serves `/health` endpoint returning HTTP 200
3. Update IAM policies if your app needs additional AWS permissions

### HTTPS Configuration
For production HTTPS:
1. Request or import an ACM certificate in the target region
2. Update `prod.tfvars` with the actual ACM certificate ARN
3. The ALB will automatically redirect HTTP to HTTPS

### Database Configuration
To use a different database engine:
1. Modify `infra/modules/database/main.tf`
2. Update engine, version, and parameters as needed
3. Adjust security group ports if using a different database port

## Troubleshooting

### Common Issues

1. **Permission denied**: Ensure AWS credentials have sufficient permissions
2. **State bucket not found**: Run bootstrap step first
3. **Health check failing**: Check EC2 instance logs via SSM Session Manager
4. **Database connection issues**: Verify security group rules and Secrets Manager access

### Debug Commands
```bash
# Format and validate code
tofu fmt -recursive
tofu validate

# Check module outputs
tofu output

# View state
tofu show
```

## Assumptions and Limitations

### Assumptions
- AWS region: ap-south-1 (configurable via variables)
- Application runs on port 8080
- Database is MySQL 8.0
- No bastion host or SSH access required
- SSM Session Manager is used for instance access

### What You Must Supply
1. **Actual ACM certificate ARN** for production HTTPS
2. **Unique S3 bucket name** in bootstrap/main.tf (globally unique)
3. **Your application code** in `user_data.sh` or via separate deployment
4. **AWS credentials** with appropriate permissions

## Contributing

1. Make changes to modules in the `modules/` directory
2. Test changes in dev environment first
3. Run `tofu fmt -recursive` before committing
4. Update documentation as needed