# Kubernetes policy guardrails

[![k8s-policy-guardrails](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/k8s-policy-guardrails.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/k8s-policy-guardrails.yml)

**The situation:** a shared cluster, many teams, and a pipeline check that anyone can skip with a
manual `kubectl apply`. These [Kyverno](https://kyverno.io) policies refuse unsafe pods at the API
server, however they are submitted.

| Policy | A pod is rejected when |
|---|---|
| `hardened-containers` | it is privileged, allows privilege escalation or may run as root |
| `require-resource-limits` | a container has no CPU and memory requests or no memory limit |
| `disallow-latest-tag` | an image has no tag or uses `latest` |
| `trusted-registry` | an image is not from `ghcr.io/ambreesh-nayak/` |
| `require-signed-app-image` | the [app image](../devsecops-pipeline/) is not signed by its own pipeline (cosign, keyless) |

Init containers are checked too. A namespace opts in with the label `guardrails=enforce`, so the
rules can be rolled out one team at a time.

## How it is tested

1. `tests/`: `kyverno test` runs each rule against one good pod and seven bad ones. No cluster needed.
2. `admission-test.sh`: the pipeline starts a Kind cluster, installs Kyverno and asks the real API
   server about each pod. Each bad pod must be refused by the rule meant to catch it.
3. The signature rule is also pointed at the wrong signer. The same image must then be refused,
   which shows that the signature is really checked.

## Run it

```bash
kyverno test tests                     # rules only

kubectl apply -f policies/             # in a cluster that has Kyverno 1.19
kubectl label namespace shop guardrails=enforce
./admission-test.sh
```

The signature check needs a `ghcr-login` registry secret in the `kyverno` namespace if the image is
private.

## Limits

This is a practice project run on a throwaway Kind cluster. A real cluster would start in `Audit`
mode, add exceptions for system workloads and also cover ephemeral containers.
