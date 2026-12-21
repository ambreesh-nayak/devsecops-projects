# Kubernetes network security on Kind

[![k8s-network-security](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/k8s-network-security.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/k8s-network-security.yml)

Three services on a local multi-node cluster, locked down and then tested.

```
browser ──► web (nginx) ──/api──► api (Flask) ──► redis (StatefulSet + volume)
```

## Controls

| Control | Where |
|---|---|
| Namespace enforces the `restricted` Pod Security Standard | `k8s/namespace.yaml` |
| All incoming traffic denied, then only outside→web, web→api, api→redis opened | `k8s/network-policy.yaml` |
| Non-root users, read-only root filesystem, all capabilities dropped, seccomp | `k8s/*.yaml` |
| No service account token in the pods | `k8s/*.yaml` |
| Each service runs as its own service account with no API rights | `k8s/rbac.yaml` |
| RBAC: `release-bot` may only roll out the three workloads; `auditor` may only read, never Secrets | `k8s/rbac.yaml` |
| Images scanned with Trivy before deployment | pipeline |

`deploy.sh` proves the policy works: web must reach the api and must **not** reach redis, otherwise
the script fails. Outgoing traffic is not restricted in this lab.

`rbac-test.sh` then asks the API server 24 `kubectl auth can-i` questions and fails if any answer is
wrong: the deployer can patch `api`, `web` and `redis` but not other apps, cannot delete, cannot read
Secrets, cannot exec into pods and cannot grant itself more rights; the auditor can read pods, logs and
network policies but cannot change anything or read Secrets; workload accounts can do nothing.

## Run it

Requirements: Docker, [kind](https://kind.sigs.k8s.io/) 0.24 or newer and kubectl.

```bash
./deploy.sh                  # create the cluster, build, deploy, test
open http://localhost:8080
kind delete cluster --name k8s-demo
```

A `Jenkinsfile` with the same stages (build, scan, push, deploy) is included as an example.
