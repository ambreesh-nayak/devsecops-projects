#!/usr/bin/env bash
# scripts/nexus-setup.sh - first-run setup for the local Nexus.
#   * replaces the generated admin password with NEXUS_PASSWORD from .env
#   * turns anonymous access off
#   * tells you whether the Community Edition licence still needs accepting
# The licence (EULA) is a decision for a person: this script never accepts it for you.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -f .env ]] && set -a && . ./.env && set +a
: "${NEXUS_PASSWORD:?set NEXUS_PASSWORD in .env}"
NEXUS=${NEXUS_URL:-http://127.0.0.1:8081}

echo "Waiting for Nexus at $NEXUS (the first start takes a minute or two)"
for _ in $(seq 1 90); do
  curl -fsS -o /dev/null "$NEXUS/service/rest/v1/status/writable" 2>/dev/null && break
  sleep 5
done

if initial=$(docker compose exec -T nexus cat /nexus-data/admin.password 2>/dev/null); then
  curl -fsS -u "admin:$initial" -X PUT -H 'Content-Type: text/plain' \
    --data "$NEXUS_PASSWORD" "$NEXUS/service/rest/v1/security/users/admin/change-password"
  docker compose exec -T nexus rm -f /nexus-data/admin.password
  echo "Admin password set from .env"
fi

curl -fsS -o /dev/null -u "admin:$NEXUS_PASSWORD" -X PUT -H 'Content-Type: application/json' \
  -d '{"enabled": false, "userId": "anonymous", "realmName": "NexusAuthorizingRealm"}' \
  "$NEXUS/service/rest/v1/security/anonymous"
echo "Anonymous access is off"

accepted=$(curl -fsS -u "admin:$NEXUS_PASSWORD" "$NEXUS/service/rest/v1/system/eula" |
  python3 -c 'import sys, json; print(json.load(sys.stdin)["accepted"])')
if [[ "$accepted" != "True" ]]; then
  cat <<MSG

Nexus Community Edition will refuse uploads until its licence is accepted.
Open $NEXUS, sign in as admin, read the End User License Agreement and accept it
if you agree. Then run the Jenkins job again.
MSG
fi
