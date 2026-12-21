# Engineering evidence map

Reviewed 21 public default-branch trees on 21 December 2026, with targeted source and CI inspection. **Backed** means a concrete implementation or exercise. **Thin** means a partial configuration, simulation of an external service or incomplete validation. **Missing** means no relevant public implementation located. Each row applies to every listed item. The second rating includes this draft. Cloud resources are evaluated as code. A lab cannot establish production use.

| Skills | Before | Draft | Evidence |
|---|---|---|---|
| AWS, EC2 launch templates, ALB, Auto Scaling | Backed | Backed | [Web tier](aws-3tier-terraform/modules/web/main.tf) |
| VPC, routing, multi-AZ design, RDS | Backed | Backed | [Network and database](aws-3tier-terraform/modules) |
| IAM, least privilege | Backed | Backed | [OIDC policies](securecloud-enterprise/terraform/github-oidc), [policy tests](https://github.com/ambreesh-nayak/iam-guardrails-lab) |
| S3 state and locking | Backed | Backed | [Bootstrap](securecloud-enterprise/bootstrap/state-backend.sh), [lockfile backend](securecloud-enterprise/terraform/backend.hcl.example) |
| EKS, ECR | Backed | Backed | [Cluster and registry](securecloud-enterprise/terraform/main.tf) |
| Lambda, S3 and security group remediation, Python | Backed | Backed | [Handler and mock tests](aws-auto-remediation) |
| CloudWatch | Thin | Backed | [Target error alarm](release-watch/cloud/alarms.yaml), [WAF metrics](release-watch/aws/main.tf) |
| CloudFormation | Missing | Backed | [Alarm template](release-watch/cloud/alarms.yaml) |
| GuardDuty, Security Hub, WAF, Route 53 | Missing | Backed | [Terraform and mock plans](release-watch/aws) |
| Terraform, Ansible, IaC, dev | Backed | Backed | [Dev root](aws-3tier-terraform/envs/dev), [Roles](linux-hardening-automation/ansible) |
| Staging and production configuration | Thin | Backed | [Environment plans](release-watch/aws), [local inventories](release-watch/ops), [idempotence](release-watch/tests/environments.sh) |
| Azure, AKS, Azure Blob | Missing | Thin | [Read-only preflight](release-watch/cloud/preflight.sh) uses simulated CLI responses in CI |
| GCP, GKE | Backed | Backed | [Cluster and node pools](https://github.com/ambreesh-nayak/commerce-devsecops-lab/blob/main/infra/gcp/main.tf) |
| GCE, Cloud Run | Missing | Thin | [Probe and service checks](release-watch/tests/preflight.sh) |
| Azure DevOps, GitLab, GitLab CI/CD, CircleCI, Cloud Build | Missing | Thin | [Portable pipeline definitions](release-watch/cloud) await native runs |
| Docker, Docker Compose, Flask, microservices | Backed | Backed | [Network lab](k8s-network-security), [Compose](devsecops-pipeline/docker-compose.yml) |
| Kubernetes, Helm, rolling deployments, automatic rollback | Backed | Backed | [Chart](devsecops-pipeline/helm), [rollback](https://github.com/ambreesh-nayak/reliability-devsecops/blob/main/scripts/deploy.sh) |
| Kubernetes RBAC | Missing | Backed | [Role and binding](release-watch/ops/rbac.yaml), [Kind authorization tests](release-watch/tests/access.sh) |
| Podman, CentOS Stream, RHEL UBI, Apache | Missing | Backed | [Container smoke tests](release-watch/tests/platform.sh). UBI covers userspace only |
| Git, GitHub, GitHub Actions, CI/CD, Trivy, SBOM, Cosign, image signing | Backed | Backed | [Build, scan, publish and sign](.github/workflows/devsecops-pipeline.yml) |
| GitOps, Argo CD | Backed | Backed | [Application sync](securecloud-enterprise/argocd/application.yaml), [manifest tests](https://github.com/ambreesh-nayak/dispatch-capacity-desk/tree/main/deploy/gitops) |
| Jenkins, Groovy, Jenkinsfile | Backed | Backed | [Build and deployment](k8s-network-security/Jenkinsfile), [release](release-watch/Jenkinsfile) |
| SonarQube SAST and quality gate | Thin | Backed | [SonarCloud PR gate](https://github.com/ambreesh-nayak/devsecops-projects/pull/3/checks), [Jenkins gate](release-watch/Jenkinsfile) awaits a server |
| Maven | Backed | Backed | [Spring build](securecloud-enterprise/app/pom.xml) |
| Gradle | Missing | Backed | [Reproducible ZIP](release-watch/build.gradle) |
| Nexus | Missing | Thin | [Publication and read-back](release-watch/Jenkinsfile) await an approved repository |
| Checkov, Gitleaks, Bandit, pip-audit | Backed | Backed | [Repository scans](.github/workflows/security.yml) |
| OWASP ZAP | Backed | Backed | [DAST plan and gate](dast-zap) |
| Kyverno, policy as code, Kind, privileged/root/unsigned pod controls | Backed | Backed | [Policies and admission tests](k8s-policy-guardrails) |
| Prometheus, Grafana, JSON, YAML | Backed | Backed | [Incident drill](incident-response-lab), [dashboard generator](release-watch/logging/dashboards.py) |
| Elasticsearch, Logstash, Kibana (ELK) | Missing | Thin | [Pipeline, data view and live test](release-watch/logging) await a running stack |
| Datadog infrastructure, log management | Thin | Thin | [Agent override](release-watch/logging/datadog.yaml) lacks live telemetry |
| Datadog APM, distributed tracing | Missing | Thin | [OTLP spans](release-watch/logging/trace.sh) cover one process. Cross-service traces remain missing |
| Linux, Ubuntu, Bash/Shell, SSH, firewall, fail2ban, backups, health checks, Nginx | Backed | Backed | [Roles and tested scripts](linux-hardening-automation) |
| TCP/IP | Backed | Backed | [Network policies and services](k8s-network-security/k8s) |
| DNS, SSL/TLS | Thin | Backed | [Alias record](release-watch/aws/main.tf), [certificate validation](release-watch/tests/tls.sh) |

## Evidence limits

Missing public proof of a five-node deployment with 15+ dashboards, production load and availability, employer deployment history, outage and delivery timings, provisioning speed, investigation time and MTTD improvements. Certifications, education, lab rankings, article readership and badges need independent sources. No inference about employment or credentials follows from a repository.

## Inventory

Counts include tracked blobs on the audited revision. Repeated application layouts were compared by path. Private repositories were excluded.

| Public snapshot | Files |
|---|---:|
| [server-stats](https://github.com/ambreesh-nayak/server-stats/tree/a2f424823206ef9d81d287fcf80f91705eae7697) | 2 |
| [log-archive](https://github.com/ambreesh-nayak/log-archive/tree/a93ef8baf8923c507f20535ebb0118dc34100eae) | 2 |
| [newapp.py](https://github.com/ambreesh-nayak/newapp.py/tree/156fbeec5786f14a87da22fb0ac47811ffcba47a) | 1 |
| [ambareeshnayak](https://github.com/ambreesh-nayak/ambareeshnayak/tree/1506651e5683e8062e682563c965d2a5a64ba5f5) | 13 |
| [devsecops-projects](https://github.com/ambreesh-nayak/devsecops-projects/tree/65b4e81a460e816788b407762d13e7ab39af6fe8) | 201 |
| [securecloud](https://github.com/ambreesh-nayak/securecloud/tree/668ada3a3743ede47ed5ecf944902e7cd88df62e) | 44 |
| [linux-ops-toolkit](https://github.com/ambreesh-nayak/linux-ops-toolkit/tree/1362e56ee803dea69de14dffab42dee1e7980e1d) | 6 |
| [iam-guardrails-lab](https://github.com/ambreesh-nayak/iam-guardrails-lab/tree/144ede322e5dc5b1f07e7e04369feab0f0b680ab) | 7 |
| [reliability-devsecops](https://github.com/ambreesh-nayak/reliability-devsecops/tree/ee79357f5fc4401a92118b66c8124d64ed9aab87) | 19 |
| [commerce-devsecops-lab](https://github.com/ambreesh-nayak/commerce-devsecops-lab/tree/fcff8a9ac9a53cd1f954cba459b4487a1f4fbd31) | 47 |
| [dispatch-capacity-desk](https://github.com/ambreesh-nayak/dispatch-capacity-desk/tree/ed4ba18a9effb2ca4261893ead2308f4517aafbc) | 35 |
| [parcel-exception-control](https://github.com/ambreesh-nayak/parcel-exception-control/tree/aa3ed191797fd5417274399688cfe6f1c7f2a1db) | 30 |
| [dark-store-allocation](https://github.com/ambreesh-nayak/dark-store-allocation/tree/e3c07cb552d0488a498fb6fa97761878cda6bcc2) | 30 |
| [returns-routing-desk](https://github.com/ambreesh-nayak/returns-routing-desk/tree/bcd83c8372e4e2b2d423aebf123e0ffe35751266) | 30 |
| [travel-seat-booking](https://github.com/ambreesh-nayak/travel-seat-booking/tree/7679e62808ac6df0be16e2e5e3c07c41a0062dd2) | 30 |
| [venue-ticketing-desk](https://github.com/ambreesh-nayak/venue-ticketing-desk/tree/f36d77a3ad0d170a0747eefa1c216453486dcd78) | 30 |
| [hotel-room-allocation](https://github.com/ambreesh-nayak/hotel-room-allocation/tree/4500e427b0f0fef5ae7382e3dc5038d6ed2ac0a3) | 30 |
| [streaming-catalog-release](https://github.com/ambreesh-nayak/streaming-catalog-release/tree/e07cf5666a012685664d8cee46df83f20b9fec55) | 30 |
| [pharma-expiry-ledger](https://github.com/ambreesh-nayak/pharma-expiry-ledger/tree/5899399bfa5295bbc0b840c00932a3c1d0800662) | 31 |
| [pharma-cold-chain-review](https://github.com/ambreesh-nayak/pharma-cold-chain-review/tree/42eae11602fa86ad60bfd2240fe98be6c24898c0) | 31 |
| [retail-order-reconciliation](https://github.com/ambreesh-nayak/retail-order-reconciliation/tree/ee49285a9e2e93e6c618a0e85df8f22dfb081dde) | 31 |
