#!/usr/bin/env bash
# rbac-test.sh - prove the RBAC rules in k8s/rbac.yaml do what they say.
# Each line asks the API server "may this identity do this?" and fails the
# script if the answer is not the expected one.
set -euo pipefail
NS=k8s-demo
fails=0

check() {  # check <expected yes|no> <service account> <verb> <resource> [name]
  local want=$1 sa=$2 verb=$3 res=$4 name=${5:-}
  local got
  got=$(kubectl auth can-i "$verb" "$res${name:+/$name}" -n "$NS" \
        --as "system:serviceaccount:$NS:$sa" 2>/dev/null || true)
  if [[ "$got" == "$want" ]]; then
    printf 'PASS  %-12s %-7s %-28s -> %s\n' "$sa" "$verb" "$res${name:+/$name}" "$got"
  else
    printf 'FAIL  %-12s %-7s %-28s -> %s (wanted %s)\n' "$sa" "$verb" "$res${name:+/$name}" "$got" "$want"
    fails=$((fails + 1))
  fi
}

echo "Workload accounts have no API rights:"
for sa in api web redis; do
  check no "$sa" get pods
  check no "$sa" list secrets
done

echo "release-bot can roll out the three workloads and nothing else:"
check yes release-bot patch deployments.apps api
check yes release-bot patch deployments.apps web
check yes release-bot patch statefulsets.apps redis
check yes release-bot watch deployments.apps
check no  release-bot patch deployments.apps some-other-app
check no  release-bot delete deployments.apps api
check no  release-bot create deployments.apps
check no  release-bot get secrets
check no  release-bot create pods/exec
check no  release-bot create rolebindings.rbac.authorization.k8s.io

echo "auditor can read but not change or see secrets:"
check yes auditor get pods
check yes auditor get pods/log
check yes auditor list networkpolicies.networking.k8s.io
check no  auditor get secrets
check no  auditor patch deployments.apps api
check no  auditor create pods/exec

echo "Nobody here has rights outside the namespace:"
for sa in release-bot auditor; do
  if kubectl auth can-i list pods -A --as "system:serviceaccount:$NS:$sa" >/dev/null 2>&1; then
    echo "FAIL  $sa can list pods in every namespace"; fails=$((fails + 1))
  else
    echo "PASS  $sa cannot list pods in every namespace"
  fi
done

if (( fails > 0 )); then echo "$fails RBAC check(s) failed"; exit 1; fi
echo "PASS: all RBAC checks"
