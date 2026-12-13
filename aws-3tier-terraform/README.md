# AWS three-tier network in Terraform

[![aws-3tier-terraform](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/aws-3tier-terraform.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/aws-3tier-terraform.yml)

```
Internet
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
| `modules/database` | RDS MySQL and its security group |
| `envs/dev` | Wires the modules together |

## Security design

- Traffic is allowed only from the tier above; outbound rules name their port.
- The default security group has no rules.
- App servers and the database have no public IP addresses, and subnets do not hand them out.
- The database password is generated and held by AWS Secrets Manager.
- Database storage is encrypted, IAM authentication is on, error and slow query logs are exported.
- The load balancer drops invalid HTTP headers.

The site is plain HTTP because the lab has no domain name. That and the other gaps are listed in
[ACCEPTED-RISKS.md](../ACCEPTED-RISKS.md).

## Deploy (creates billable resources)

```bash
cd envs/dev
terraform init
terraform plan
terraform apply
terraform output website_url
terraform destroy    # clean up afterwards
```

The pipeline runs `terraform fmt`, `terraform validate` and `tflint`. It never runs `apply`.
