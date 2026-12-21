#!/usr/bin/env bash
# sonar/scan.sh - run a SonarQube scan against a local, throwaway SonarQube server
# and fail if the project does not pass its quality gate.
#
# Needs: a SonarQube server at $SONAR_URL that still has its first-start admin
# login, and SONAR_ADMIN_PASSWORD set to the new password to give it.
# Start one with:  docker compose -f sonar/compose.yaml up -d
set -euo pipefail
cd "$(dirname "$0")/.."

SONAR_URL=${SONAR_URL:-http://localhost:9000}
SCANNER_IMAGE=sonarsource/sonar-scanner-cli:12.5.0.4351_8.5.0
: "${SONAR_ADMIN_PASSWORD:?set SONAR_ADMIN_PASSWORD to the admin password to use}"

echo "Waiting for SonarQube at $SONAR_URL"
for _ in $(seq 1 90); do
  status=$(curl -fsS "$SONAR_URL/api/system/status" 2>/dev/null | python3 -c 'import sys,json;print(json.load(sys.stdin)["status"])' 2>/dev/null || true)
  [[ "$status" == "UP" ]] && break
  sleep 5
done
[[ "${status:-}" == "UP" ]] || { echo "SonarQube did not start"; exit 1; }

# A fresh server forces a password change on first use. Do it once, quietly
# skip if it was already done on an earlier run.
default_login="admin"
curl -fsS -o /dev/null -u "$default_login:$default_login" -X POST "$SONAR_URL/api/users/change_password" \
  --data-urlencode "login=$default_login" \
  --data-urlencode "previousPassword=$default_login" \
  --data-urlencode "password=$SONAR_ADMIN_PASSWORD" || true

# Short-lived analysis token, never written to disk.
token_name="scan-$(date +%s)"
SONAR_TOKEN=$(curl -fsS -u "$default_login:$SONAR_ADMIN_PASSWORD" -X POST "$SONAR_URL/api/user_tokens/generate" \
  --data-urlencode "name=$token_name" | python3 -c 'import sys,json;print(json.load(sys.stdin)["token"])')
export SONAR_TOKEN

# The built-in gate judges only new code, which on a fresh server is everything
# and nothing at once. This gate judges the whole project instead.
gate=lab-gate
api() { curl -fsS -o /dev/null -u "$default_login:$SONAR_ADMIN_PASSWORD" -X POST "$SONAR_URL/api/$1" "${@:2}"; }
if api qualitygates/create --data-urlencode "name=$gate" 2>/dev/null; then
  while read -r metric op limit; do
    api qualitygates/create_condition --data-urlencode "gateName=$gate" \
      --data-urlencode "metric=$metric" --data-urlencode "op=$op" --data-urlencode "error=$limit"
  done <<'CONDITIONS'
coverage LT 80
bugs GT 0
vulnerabilities GT 0
security_hotspots_reviewed LT 100
code_smells GT 5
duplicated_lines_density GT 3
CONDITIONS
fi
api projects/create --data-urlencode "project=devsecops-pipeline" --data-urlencode "name=devsecops-pipeline" 2>/dev/null || true
api qualitygates/select --data-urlencode "gateName=$gate" --data-urlencode "projectKey=devsecops-pipeline"

# Coverage report for the quality gate's coverage condition.
python3 -m pytest -q app --cov=app --cov-report=xml:coverage.xml

# --network host lets the scanner container reach a server on localhost.
# The folder is mounted at the same path so coverage.xml's paths still match.
status=0
docker run --rm --network host \
  -e SONAR_TOKEN \
  -e SONAR_HOST_URL="$SONAR_URL" \
  -v "$PWD:$PWD" -w "$PWD" \
  "$SCANNER_IMAGE" \
  -Dsonar.projectBaseDir="$PWD" \
  -Dsonar.qualitygate.wait=true \
  -Dsonar.qualitygate.timeout=300 || status=$?

curl -fsS -o /dev/null -u "$default_login:$SONAR_ADMIN_PASSWORD" -X POST "$SONAR_URL/api/user_tokens/revoke" \
  --data-urlencode "name=$token_name" || true

echo "Open issues:"
curl -fsS -u "$default_login:$SONAR_ADMIN_PASSWORD" \
  "$SONAR_URL/api/issues/search?componentKeys=devsecops-pipeline&resolved=false&ps=100" |
  python3 sonar/print_issues.py

if (( status != 0 )); then echo "FAIL: quality gate did not pass"; exit "$status"; fi
echo "PASS: quality gate passed"
