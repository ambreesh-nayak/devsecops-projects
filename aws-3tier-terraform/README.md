# AWS three-tier network in Terraform

[![aws-3tier-terraform](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/aws-3tier-terraform.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/aws-3tier-terraform.yml)

```
Internet
   │  Route 53 name (optional) → AWS WAF
   │  HTTP 80
Application load balancer     public subnets, 2 zones
   │  HTTP 80
Auto Scaling group (nginx)    private app subnets, outbound through NAT
   │  MySQL 3306
RDS MySQL                     private database subnets
```

| Path | Contents |
|---|---|
| `modules/network` | VPC, subnets, internet and NAT gateways, route tables |
| `modules/web` | Load balancer, launch template (IMDSv2), Auto Scaling group, CPU scaling |
| `modules/web/waf.tf` | AWS WAF web ACL on the load balancer, with request logging |
| `modules/web/dns.tf` | Optional Route 53 alias record and health check |
| `modules/database` | RDS MySQL and its security group |
| `envs/dev`, `envs/staging`, `envs/prod` | One root module per environment, each with its own state file |
| `state-backend` | S3 bucket (versioned, KMS encrypted, private, TLS only) and DynamoDB lock table for remote state |

## Security design

- Traffic is allowed only from the tier above; outbound rules name their port.
- The default security group has no rules.
- App servers and the database have no public IP addresses, and subnets do not hand them out.
- The database password is generated and held by AWS Secrets Manager.
- Database storage is encrypted, IAM authentication is on, error and slow query logs are exported.
- The load balancer drops invalid HTTP headers.
- AWS WAF sits in front of the load balancer with five AWS managed rule groups (common attacks,
  known bad inputs including Log4j, SQL injection, IP reputation, anonymous sources) and blocks any
  address that sends more than 1,000 requests in 5 minutes. Decisions are logged to CloudWatch,
  with the `authorization` and `cookie` headers redacted.
- With `domain_name` and `route53_zone_id` set, Route 53 points the name at the load balancer and
  health-checks the site every 30 seconds.

The site is plain HTTP because the lab has no domain name. That and the other gaps are listed in
[ACCEPTED-RISKS.md](../ACCEPTED-RISKS.md).

## Environments

| | dev | staging | prod |
|---|---|---|---|
| VPC | 10.20.0.0/16 | 10.30.0.0/16 | 10.40.0.0/16 |
| App servers | t3.micro, 2 to 4 | t3.small, 2 to 4 | t3.medium, 3 to 9 |
| Database | db.t3.micro, one zone | db.t3.small, one zone | db.t3.medium, Multi-AZ |
| Deletion protection and final snapshot | off | off | on |
| Performance Insights (KMS key) | off | off | on |

Each environment keeps its state at `3tier/<env>/terraform.tfstate` in the shared state bucket,
locked in DynamoDB while a plan or apply runs. Separate state means a mistake in dev cannot touch
prod.

## Deploy (creates billable resources)

Once, create the state bucket and lock table:

```bash
cd state-backend
terraform init && terraform apply -var bucket_name=<unique-name>
```

Put that bucket name in `envs/<env>/backend.hcl`, then for each environment:

```bash
cd envs/dev                            # or envs/staging, envs/prod
terraform init -backend-config=backend.hcl
terraform plan
terraform apply                       # or add -var domain_name=shop.example.com -var route53_zone_id=Z123...
terraform output website_url
terraform destroy    # clean up afterwards
```

The pipeline runs `terraform fmt`, `terraform validate` on the state backend and all three
environments, and `tflint`. It never runs `apply` and never touches state.
