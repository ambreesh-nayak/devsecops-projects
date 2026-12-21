#!/usr/bin/env bash
# scripts/run-pipeline.sh - start the securecloud-release job through the Jenkins API,
# wait for it, print its log, and exit non-zero unless it succeeded.
# Usage: scripts/run-pipeline.sh [PUBLISH=true|false]
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -f .env ]] && set -a && . ./.env && set +a
: "${JENKINS_ADMIN_PASSWORD:?set JENKINS_ADMIN_PASSWORD}"
JENKINS=${JENKINS_URL:-http://127.0.0.1:8090}
JOB=securecloud-release
PUBLISH=${1:-PUBLISH=true}; PUBLISH=${PUBLISH#PUBLISH=}
jar=$(mktemp); trap 'rm -f "$jar"' EXIT
api() { curl -fsS -u "admin:$JENKINS_ADMIN_PASSWORD" -b "$jar" -c "$jar" "$@"; }

echo "Waiting for Jenkins and the $JOB job"
for _ in $(seq 1 90); do
  api -o /dev/null "$JENKINS/job/$JOB/api/json" 2>/dev/null && break
  sleep 5
done

crumb=$(api "$JENKINS/crumbIssuer/api/json" | python3 -c 'import sys, json; d = json.load(sys.stdin); print(d["crumbRequestField"] + ":" + d["crumb"])')
next=$(api "$JENKINS/job/$JOB/api/json" | python3 -c 'import sys, json; print(json.load(sys.stdin)["nextBuildNumber"])')

api -o /dev/null -X POST -H "$crumb" "$JENKINS/job/$JOB/buildWithParameters?PUBLISH=$PUBLISH"
echo "Started $JOB #$next (PUBLISH=$PUBLISH)"

result=""
for _ in $(seq 1 180); do
  result=$(api "$JENKINS/job/$JOB/$next/api/json" 2>/dev/null |
    python3 -c 'import sys, json; r = json.load(sys.stdin)["result"]; print(r or "")' 2>/dev/null || true)
  [[ -n "$result" ]] && break
  sleep 5
done

api "$JENKINS/job/$JOB/$next/consoleText" || true
echo "Result: ${result:-TIMED OUT}"
[[ "$result" == "SUCCESS" ]]
