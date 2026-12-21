#!/usr/bin/env bash
# deploy.sh - create a Kind cluster, build and load images, deploy, and smoke test.
set -euo pipefail
cd "$(dirname "$0")"
CLUSTER=${CLUSTER:-k8s-demo}

kind get clusters | grep -qx "$CLUSTER" || kind create cluster --name "$CLUSTER" --config kind-config.yaml

docker build -t k8s-demo-api:local services/api
docker build -t k8s-demo-web:local services/web
kind load docker-image k8s-demo-api:local k8s-demo-web:local --name "$CLUSTER"

kubectl apply -k k8s
kubectl -n k8s-demo rollout status statefulset/redis --timeout=180s
kubectl -n k8s-demo rollout status deployment/api --timeout=180s
kubectl -n k8s-demo rollout status deployment/web --timeout=180s

echo "Smoke test:"
# Wait until web can reach api and redis; a read does not change the count.
curl -fsS --retry 30 --retry-delay 2 --retry-all-errors -o /dev/null http://localhost:8080/api/visits
for _ in 1 2 3; do curl -fsS -X POST http://localhost:8080/api/visits; echo; done
curl -fsS http://localhost:8080/api/visits | grep -q '"visits":3' || { echo "FAIL: expected 3 visits"; exit 1; }
echo "PASS: 3 visits counted through web -> api -> redis"

echo "Network policy test:"
kubectl -n k8s-demo exec deploy/web -- nc -z -w 3 api 5000
if kubectl -n k8s-demo exec deploy/web -- nc -z -w 3 redis 6379; then
  echo "FAIL: web can reach redis"; exit 1
fi
echo "PASS: web reaches api and is blocked from redis"
echo "RBAC test:"
./rbac-test.sh
echo "Open http://localhost:8080"
