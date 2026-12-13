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

## Kubernetes

| Rule | Where | Why |
|---|---|---|
| CKV_K8S_14 | devsecops-pipeline | The manifest uses `latest`; pin the commit SHA tag for a real release |
| CKV_K8S_43 | all manifests | Images are not pinned by digest; they are rebuilt on every run |
| CKV_K8S_15 | k8s-network-security | Images are loaded straight into Kind, so they are not pulled |

## Python (Bandit)

| Rule | Where | Why |
|---|---|---|
| B104 | the services | They run in containers and must listen on all interfaces |
| B310 | incident lab drill and responder | The URLs are fixed HTTP addresses from the lab's own configuration |
| B311 | incident lab app | Random numbers only decide which requests to fail, nothing secret |
