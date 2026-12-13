# AWS security auto-remediation

[![aws-auto-remediation](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/aws-auto-remediation.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/aws-auto-remediation.yml)

**The situation:** someone opens SSH to the whole internet "just for a minute", or turns off a
bucket's public access block, and nobody notices for weeks. This function notices within the
CloudTrail delivery delay, undoes the change and sends an alert.

```mermaid
flowchart LR
  change[API call] --> trail[CloudTrail] --> bus[EventBridge rule] --> fn[Lambda]
  fn -->|revoke rule / block public access| aws[(EC2, S3)]
  fn -->|alert| sns[SNS]
  bus -.->|failed events| dlq[SQS dead letter queue]
```

| Change | What the function does |
|---|---|
| Security group opens 22, 3389, 3306, 5432, 6379, 9200, 27017 or all traffic to `0.0.0.0/0` or `::/0` | Removes only the internet-wide part; other addresses on the same rule stay |
| Bucket ACL, policy or public access block changes while Block Public Access is not fully on | Turns all four Block Public Access settings on |

## Safe rollout

- `dry_run` is **true** by default: it only reports. Read the alerts for a while, then set it to `false`.
- A resource tagged `auto-remediation=exempt` is reported and left alone. Anyone who can tag a
  resource can exempt it, so a real account should restrict that tag with IAM or an SCP.
- The function reads the live rules before acting, so it does not trust the request inside the event.

## Test without an AWS account

```bash
pip install -r requirements-dev.txt
pytest -q tests          # 17 tests against moto, an in-memory fake of AWS
```

## Deploy (uses a real AWS account)

CloudTrail must be recording management events in the region.

```bash
cd terraform
terraform init
terraform apply -var alert_email=you@example.com   # reports only
terraform apply -var alert_email=you@example.com -var dry_run=false
```

## Limits

This is a practice project. It is tested against a fake AWS and has not run in a live account.
It does not handle `ModifySecurityGroupRules`, and it covers one region per deployment.
