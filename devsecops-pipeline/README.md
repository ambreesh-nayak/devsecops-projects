# DevSecOps pipeline

[![devsecops-pipeline](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/devsecops-pipeline.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/devsecops-pipeline.yml)

A small Flask service taken from commit to signed container image, with the checks in between.

```mermaid
flowchart LR
  push[git push] --> test[flake8 + pytest]
  push --> iac[terraform validate + helm lint]
  push --> scans[Repository security checks]
  scans --> build[build image]
  test --> build[build image]
  iac --> build
  build --> trivy[Trivy gate]
  trivy --> sbom[SBOM]
  sbom --> ghcr[push to GHCR]
  ghcr --> sign[cosign sign]
```

Secret, code, dependency and configuration scans must pass before the image build via the reusable `security` workflow.
Pushing and signing happen only on `main`.

| Folder | Contents |
|---|---|
| `app/` | Flask service and tests; endpoints `/`, `/health`, `/ready`, `/metrics` |
| `Dockerfile` | Two-stage build, non-root user, healthcheck |
| `terraform/` | VPC, EKS and ECR (KMS encrypted, scan on push) |
| `k8s/`, `helm/` | Deployment with non-root user, read-only filesystem, no capabilities; HPA, NetworkPolicy |
| `k8s/argocd-application.yaml` | Argo CD keeps a cluster in sync with `k8s/` |
| `monitoring/` | Prometheus scrape config, alert rules, Grafana data source |

## Run locally

```bash
cp .env.example .env          # then set GRAFANA_ADMIN_PASSWORD
make install
make test
make up                       # app :8080, Prometheus :9090, Grafana :3000
curl localhost:8080/health
```

## Verify the signature

```bash
cosign verify ghcr.io/ambreesh-nayak/devsecops-app:latest \
  --certificate-identity "https://github.com/ambreesh-nayak/devsecops-projects/.github/workflows/devsecops-pipeline.yml@refs/heads/main" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com
```

## Deploy to AWS (costs money)

```bash
cd terraform && terraform init && terraform apply
$(terraform output -raw kubeconfig_command)
cd .. && make helm-install    # or: make k8s-apply
```

Run `terraform destroy` afterwards. A new GHCR package is private, so make it public or add a pull
secret before deploying. The pipeline lints and scans the manifests but does not deploy them.
