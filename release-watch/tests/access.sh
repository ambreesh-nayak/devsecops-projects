set -euo pipefail
kubectl apply -f ops/rbac.yaml
check() {
  local answer rc=0
  answer=$(kubectl auth can-i --as=system:serviceaccount:release-watch:observer -n "$2" "${@:3}") || rc=$?
  [[ "$answer" == "$1" && "$rc" -le 1 ]]
}
check yes release-watch get pods
check yes release-watch get pods --subresource=log
check no release-watch get secrets
check no release-watch create pods --subresource=exec
check no release-watch delete pods
check no default get pods
