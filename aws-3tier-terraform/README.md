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
| `envs/dev` | Wires the modules together |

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

## Deploy (creates billable resources)

```bash
cd envs/dev
terraform init
terraform plan
terraform apply                       # or add -var domain_name=shop.example.com -var route53_zone_id=Z123...
terraform output website_url
terraform destroy    # clean up afterwards
```

The pipeline runs `terraform fmt`, `terraform validate` and `tflint`. It never runs `apply`.
