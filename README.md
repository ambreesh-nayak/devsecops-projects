# DevSecOps Projects

[![security](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/security.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/security.yml)

Hands-on projects by **Ambareesh Nayak** (Pune), with security checks built into every pipeline.

These are practice projects. None of them has served production traffic, and the AWS Terraform is
validated and scanned but not applied to a live account by the pipelines.

## Release Watch

[Try the canary decision lab](release-watch) · [Inspect the skill evidence map](EVIDENCE.md) · [Review the tests](.github/workflows/release-watch.yml)

Compare the same request sample across three deployment environments, inspect the AWS mock plans and test what a Kubernetes observer can read.

## Start here: three-tier application projects

| Project | Application tiers | What to review |
|---|---|---|
| [Atlas Market](https://github.com/ambreesh-nayak/commerce-devsecops-lab) | React storefront → TypeScript gateway and Flask API → PostgreSQL | [Verification notes](https://github.com/ambreesh-nayak/commerce-devsecops-lab/blob/main/docs/verification.md), security gates and rolling-release design. The replica range is configuration, not a load-test result. |
| [Kubernetes Network Security](k8s-network-security/) | NGINX web → Flask API → Redis with persistent storage | [Kind test script](k8s-network-security/deploy.sh) for the visit counter and tier isolation. |

The [AWS three-tier Terraform lab](aws-3tier-terraform/) demonstrates isolated network tiers, not a complete web application. The other entries below show individual DevSecOps skills; they do not need extra application tiers.

## DevSecOps project catalog

| Project | What it shows | Pipeline |
|---|---|---|
| [SecureCloud Java DevOps lab](securecloud-enterprise/) | Spring Boot, Trivy, Terraform/EKS, Kubernetes autoscaling, Datadog and regional recovery | [GitHub Actions](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/securecloud-lab.yml) |
| [devsecops-pipeline](devsecops-pipeline/) | Test, SonarQube quality gate, scan, SBOM, sign and publish a container; EKS Terraform, Helm, Argo CD, monitoring | [![devsecops-pipeline](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/devsecops-pipeline.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/devsecops-pipeline.yml) |
| [incident-response-lab](incident-response-lab/) | Break a service on purpose, alert, roll back, find the cause in ELK logs, write the postmortem | [![incident-response-lab](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/incident-response-lab.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/incident-response-lab.yml) |
| [aws-3tier-terraform](aws-3tier-terraform/) | Three-tier AWS network with least-open firewall rules | [![aws-3tier-terraform](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/aws-3tier-terraform.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/aws-3tier-terraform.yml) |
| [k8s-network-security](k8s-network-security/) | Restricted pods, default-deny network policies and least-privilege RBAC, tested on a real Kind cluster | [![k8s-network-security](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/k8s-network-security.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/k8s-network-security.yml) |
| [linux-hardening-automation](linux-hardening-automation/) | Ansible server hardening and tested Bash scripts | [![linux-hardening-automation](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/linux-hardening-automation.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/linux-hardening-automation.yml) |
| [aws-auto-remediation](aws-auto-remediation/) | A Lambda that undoes internet-open firewall rules and public S3 settings, and alerts | [![aws-auto-remediation](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/aws-auto-remediation.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/aws-auto-remediation.yml) |
| [k8s-policy-guardrails](k8s-policy-guardrails/) | Kyverno rules that refuse unsafe and unsigned pods, proven on a real Kind cluster | [![k8s-policy-guardrails](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/k8s-policy-guardrails.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/k8s-policy-guardrails.yml) |
| [dast-zap](dast-zap/) | OWASP ZAP attacks a running website and fails the build on findings | [![dast-zap](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/dast-zap.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/dast-zap.yml) |
| [jenkins-nexus-pipeline](jenkins-nexus-pipeline/) | Jenkins configured as code builds, tests and Trivy-scans a Spring Boot service, then publishes it to Nexus | [![jenkins-nexus-pipeline](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/jenkins-nexus-pipeline.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/jenkins-nexus-pipeline.yml) |

## Security checks

| Check | Tool | Fails the run when |
|---|---|---|
| Secrets, whole git history | Gitleaks | anything that looks like a credential is found |
| Python code | Bandit | a finding has no written justification |
| Python code quality and security | SonarQube | the quality gate fails (coverage under 80%, any bug or vulnerability, unreviewed hotspots) |
| Python dependencies | pip-audit | a package has a known vulnerability |
| Terraform, Kubernetes, Dockerfiles, Ansible, workflows | Checkov | a rule fails and is not listed as accepted |
| Container images | Trivy | a HIGH or CRITICAL flaw with an available fix is found |
| Running website | OWASP ZAP | an alert of risk Low or higher is raised |

The published image also gets a software bill of materials and a keyless cosign signature.
Third-party actions are pinned to commit SHAs.

Some rules are deliberately skipped, mostly to keep lab cost at zero. Every one is listed with its
reason in [ACCEPTED-RISKS.md](ACCEPTED-RISKS.md).

## Run the checks yourself

```bash
pip install bandit==1.9.4 pip-audit==2.10.1 checkov==3.4.15
bandit -r . -x '*/tests/*'
pip-audit -r devsecops-pipeline/app/requirements-dev.txt
checkov -d . --skip-path k8s-policy-guardrails/tests --framework terraform kubernetes dockerfile ansible github_actions
gitleaks git .
```

