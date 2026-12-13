#!/usr/bin/env bash
# Ask a real API server, with Kyverno installed, whether it would accept each test pod.
# --dry-run=server runs admission control without creating anything.
set -euo pipefail
cd "$(dirname "$0")"

kubectl create namespace shop --dry-run=client -o yaml | kubectl apply -f -
kubectl label namespace shop guardrails=enforce --overwrite

dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
awk -v dir="$dir" '/^---$/ {n++; next} {print > (dir "/" n+0 ".yaml")}' tests/pods.yaml

failures=0
check() { # check <file> <accepted | name of the policy that must reject it>
  local output verdict=accepted
  output=$(kubectl apply --dry-run=server -f "$1" 2>&1) || verdict=rejected
  if [[ $2 == accepted && $verdict == accepted ]] ||
     [[ $2 != accepted && $verdict == rejected && $output == *"$2"* ]]; then
    echo "PASS  $(basename "$1"): $verdict"
  else
    echo "FAIL  $(basename "$1"): expected $2, got $verdict: $output"
    failures=$((failures + 1))
  fi
}

for file in "$dir"/*.yaml; do
  name=$(awk '/^  name:/ {print $2; exit}' "$file")
  case $name in
    good) expected=accepted ;;
    privileged | escalation | runs-as-root) expected=hardened-containers ;;
    no-limits) expected=require-resource-limits ;;
    latest-tag | no-tag) expected=disallow-latest-tag ;;
    other-registry) expected=trusted-registry ;;
    *) echo "unknown test pod: $name"; exit 1 ;;
  esac
  check "$file" "$expected"
done

echo "--- image signature"
apply_signature_policy() { # apply_signature_policy <workflow file the signature must come from>
  kubectl delete imagevalidatingpolicy require-signed-app-image --ignore-not-found
  sed "s/devsecops-pipeline\.yml@/$1@/" signature/require-signed-image.yaml | kubectl apply -f -
  for _ in $(seq 1 30); do
    [[ $(kubectl get imagevalidatingpolicy require-signed-app-image \
      -o jsonpath='{.status.conditionStatus.ready}') == true ]] && sleep 5 && return
    sleep 2
  done
  echo "signature policy did not become ready"; exit 1
}

apply_signature_policy devsecops-pipeline.yml
check tests/signed-pod.yaml accepted
# Same image, but now expect another signer: it must be refused, or nothing is being verified.
apply_signature_policy some-other-workflow.yml
check tests/signed-pod.yaml require-signed-app-image

[[ $failures -eq 0 ]] || { echo "$failures check(s) failed"; exit 1; }
echo "All admission checks passed."
