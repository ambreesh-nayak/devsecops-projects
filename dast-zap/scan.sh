#!/usr/bin/env bash
# Start the app on localhost, attack it with ZAP, and exit with ZAP's verdict.
#   ./scan.sh            scan the hardened app (should pass)
#   HARDENED=0 ./scan.sh scan it with the protections off (should fail)
# ZAP_SH must point at zap.sh if it is not on the PATH.
set -euo pipefail
cd "$(dirname "$0")"

export HARDENED=${HARDENED:-1}
export REPORT_DIR=${REPORT_DIR:-$PWD/reports/hardened-$HARDENED}
ZAP_SH=${ZAP_SH:-zap.sh}
mkdir -p "$REPORT_DIR"

if curl -fsS --noproxy '*' http://127.0.0.1:5000/health >/dev/null 2>&1; then
  echo "Port 5000 is already in use, so the wrong app could be scanned." >&2
  exit 2
fi

python app/app.py &
app=$!
home=$(mktemp -d)
trap 'kill "$app" 2>/dev/null || true; rm -rf "$home"' EXIT

for _ in $(seq 1 30); do
  curl -fsS --noproxy '*' http://127.0.0.1:5000/health >/dev/null 2>&1 && break
  sleep 1
done
curl -fsS --noproxy '*' http://127.0.0.1:5000/health >/dev/null

"$ZAP_SH" -cmd -silent -dir "$home" -autorun "$PWD/zap/plan.yaml"
