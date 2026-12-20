# Accepted risks

Checks that are switched off on purpose. Each skip is also written next to the code it applies to.
Before using any of this for real workloads, revisit the whole list.

## AWS (Terraform)

| Rule | Where | Why it is accepted in the lab | What production would do |
|---|---|---|---|
| CKV_AWS_2, 103, 378, CKV2_AWS_20 | web load balancer | No domain name, so no TLS certificate. Traffic is plain HTTP. | ACM certificate, HTTPS listener, redirect |
| CKV_AWS_260 | web load balancer | It is a public website, so port 80 is open | Keep open, on 443 |
| CKV2_AWS_28 | web load balancer | WAF costs money every month | Attach AWS WAF |
| CKV_AWS_91 | web load balancer | Access logs need an S3 bucket | Turn on access logs |
| CKV2_AWS_11 | VPC | Flow logs cost money | Turn on VPC flow logs |
| CKV_AWS_150, 293 | load balancer, database | Deletion protection would block `terraform destroy` | Turn on |
| CKV_AWS_157 | database | Multi-AZ is a variable, off in dev | Turn on |
| CKV_AWS_118 | database | Enhanced monitoring costs money | Turn on |
| CKV_AWS_394 | availability zone lookup | The list is sliced to a fixed count | Same |
| CKV_TF_1 | EKS project modules | Registry modules are pinned by version, not commit hash | Pin by commit hash |
| CKV_AWS_117 | remediation Lambda | It only calls AWS APIs, so it needs no VPC | Same |
| CKV_AWS_158, 173 | remediation logs and variables | AWS-managed encryption; the values are not secret | Customer KMS key |
| CKV_AWS_272 | remediation Lambda | Code signing needs AWS Signer set up | Sign the package |
| CKV2_AWS_3 | GuardDuty detector | Single-account lab, no AWS Organization | Enable GuardDuty for the whole organization |

## Kubernetes

| Rule | Where | Why |
|---|---|---|
| CKV_K8S_14 | devsecops-pipeline | The manifest uses `latest`; pin the commit SHA tag for a real release |
| CKV_K8S_43 | all manifests | Images are not pinned by digest; they are rebuilt on every run |
| CKV_K8S_15 | k8s-network-security | Images are loaded straight into Kind, so they are not pulled |
| whole folder | k8s-policy-guardrails/tests | Test pods, most of them unsafe on purpose so the policies can reject them |

## Logging (ELK)

| Rule | Where | Why |
|---|---|---|
| Elasticsearch and Kibana without login or TLS | incident-response-lab | Single-machine lab, ports bound to 127.0.0.1 only; a shared cluster turns on `xpack.security` with TLS and a Filebeat API key |

## SonarQube

| Rule | Where | Why |
|---|---|---|
| python:S4502 (CSRF protection) | devsecops-pipeline/app/main.py | Every route is GET and the API uses no cookies or sessions, so there is nothing to forge |

## Website attack test (ZAP)

| Rule | Where | Why |
|---|---|---|
| 10106 HTTP Only Site | dast-zap | The scan runs on localhost without TLS; a deployment ends TLS at the load balancer |

## Python (Bandit)

| Rule | Where | Why |
|---|---|---|
| B104 | the services | They run in containers and must listen on all interfaces |
| B310 | incident lab drill and responder | The URLs are fixed HTTP addresses from the lab's own configuration |
| B311 | incident lab app | Random numbers only decide which requests to fail, nothing secret |
