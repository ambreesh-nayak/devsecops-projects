# DevSecOps pipeline

[![devsecops-pipeline](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/devsecops-pipeline.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/devsecops-pipeline.yml)

A small Flask service taken from commit to signed container image, with the checks in between.

```mermaid
flowchart LR
  push[git push] --> test[flake8 + pytest]
  push --> iac[terraform validate + helm lint]
  test --> build[build image]
  iac --> build
  build --> trivy[Trivy gate]
  trivy --> sbom[SBOM]
  sbom --> ghcr[push to GHCR]
  ghcr --> sign[cosign sign]
```

Secret, code, dependency and configuration scans run separately in the repo-wide `security` workflow.
Pushing and signing happen only on `main`.

| Folder | Contents |
|---|---|
| `app/` | Flask service and tests; endpoints `/`, `/health`, `/ready`, `/metrics` |
| `Dockerfile` | Two-stage build, non-root user, healthcheck |
| `terraform/` | VPC, EKS and ECR (KMS encrypted, scan on push) |
| `k8s/`, `helm/` | Deployment with non-root user, read-only filesystem, no capabilities; HPA, NetworkPolicy |
| `k8s/argocd-application.yaml` | Argo CD keeps a cluster in sync with `k8s/` |
| `sonar/`, `sonar-project.properties` | SonarQube SAST scan with a quality gate on the whole code base |
| `monitoring/` | Prometheus scrape config, alert rules, Grafana data source |

## SonarQube quality gate

The `sonarqube` job starts a throwaway SonarQube Community server, gives it a per-run admin password,
creates a short-lived token, measures test coverage and runs the scanner. It fails the build unless
the whole code base (not only new code) passes this gate:

| Condition | Fails when |
|---|---|
| Coverage | below 80% |
| Bugs, vulnerabilities | more than 0 |
| Security hotspots reviewed | below 100% |
| Code smells | more than 5 |
| Duplicated lines | above 3% |

The first scan found two vulnerabilities, both fixed: the development server bound to every
interface (now `127.0.0.1` unless `HOST` is set; the container uses gunicorn), and a CSRF warning
that does not apply to a GET-only API with no cookies (marked with the reason in `app/main.py`).

```bash
SONAR_ADMIN_PASSWORD='<choose one>' make sonar   # then open http://localhost:9000
```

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
