# DevSecOps engineering portfolio

**Ambareesh Nayak** · Pune, India · AWS infrastructure, Kubernetes security and release engineering

[Security runs](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/security.yml) · [Accepted risks](ACCEPTED-RISKS.md) · [Incident drill report](incident-response-lab/postmortems/2026-12-13-drill-report.md)

Nine hands-on labs cover the path from a code change to a signed container, then explore how to restrict traffic, enforce deployment policy and recover from failure. These are practice environments. CI does not provision AWS resources or serve production traffic.

## Start here

| Engineering question | Project | Evidence to inspect |
|---|---|---|
| What can block a release? | [DevSecOps pipeline](devsecops-pipeline/) | [Build, scan and signing jobs](.github/workflows/devsecops-pipeline.yml) for a Flask service |
| How would a Java service run on EKS? | [SecureCloud](securecloud-enterprise/) | [Architecture diagram](securecloud-enterprise/docs/diagrams/SecureCloud-Architecture-DR.svg), [Terraform](securecloud-enterprise/terraform/) and [recovery procedure](securecloud-enterprise/docs/DISASTER-RECOVERY.md) |
| How do you respond to a spike in errors? | [Incident response](incident-response-lab/) | [High error rate runbook](incident-response-lab/runbooks/high-error-rate.md) and [drill results](incident-response-lab/postmortems/2026-12-13-drill-report.md) |

## Release controls

The Flask pipeline runs three independent checks before building the image. A failed check blocks the downstream job. Pull requests stop after the software bill of materials (SBOM). Only runs on main can publish and sign.

```mermaid
flowchart TD
  A[Flask change] --> B[Lint and test]
  A --> C[Terraform and Helm]
  A --> D[Repository security scans]
  B --> E[Build container]
  C --> E
  D --> E
  E --> F[Trivy image scan]
  F --> G[SPDX SBOM]
  G --> H{Main branch release?}
  H -->|Yes| I[Push to GHCR]
  I --> J[Sign digest with Cosign]
  H -->|No| K[End verification]
```

[Repository security checks](.github/workflows/security.yml) scan Git history with Gitleaks, Python code with Bandit, Python dependencies with pip-audit and infrastructure with Checkov. Trivy blocks fixable HIGH and CRITICAL image findings. Check the [Actions history](https://github.com/ambreesh-nayak/devsecops-projects/actions) for each commit’s actual results.

SecureCloud has a [separate workflow](.github/workflows/securecloud-lab.yml) for Terraform validation, Maven tests, image scanning and HTTP readiness checks. EKS deployment, Datadog integration and regional recovery are optional exercises.

## Infrastructure and security labs

| Lab | What to inspect |
|---|---|
| [AWS three-tier networking](aws-3tier-terraform/) | Terraform network boundaries and security group rules |
| [AWS auto-remediation](aws-auto-remediation/) | Lambda responses to public S3 settings and exposed firewall rules |
| [Kubernetes network security](k8s-network-security/) | [Kind isolation test](k8s-network-security/deploy.sh) for NGINX, Flask and Redis |
| [Kubernetes policy guardrails](k8s-policy-guardrails/) | Kyverno admission policies for unsafe pods and unsigned images |
| [Linux hardening](linux-hardening-automation/) | Ansible configuration and Bash tests |
| [OWASP ZAP](dast-zap/) | [Regression test](dast-zap/gate-test.sh) comparing vulnerable and hardened local apps |

## Run a local check

From the repository root, use Python 3.12 and a virtual environment to reproduce the Flask lint and test steps without cloud credentials.

```bash
cd devsecops-pipeline
venv_dir="$(mktemp -d)"
python3.12 -m venv "$venv_dir"
source "$venv_dir/bin/activate"
python -m pip install -r app/requirements-dev.txt
flake8 app --max-line-length 100
pytest -q app
```

For the Java service, follow the [SecureCloud lab guide](securecloud-enterprise/docs/LAB.md). Review cost, region and cleanup instructions before creating resources in AWS.

## Related application

[Atlas Market](https://github.com/ambreesh-nayak/commerce-devsecops-lab) is a separate three-tier project with a React storefront, TypeScript gateway, Flask API and PostgreSQL. Its [verification notes](https://github.com/ambreesh-nayak/commerce-devsecops-lab/blob/main/docs/verification.md) distinguish tested behavior from configured scaling limits.
