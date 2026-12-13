#!/usr/bin/env bash
# service-watchdog.sh - restart a systemd service if it is down, with a webhook alert.
# Usage: service-watchdog.sh <service> [webhook_url]
# Cron example: */5 * * * * /opt/scripts/service-watchdog.sh nginx https://hooks.slack.com/...
set -euo pipefail

SERVICE=${1:?Usage: $0 <service> [webhook_url]}
WEBHOOK=${2:-}

notify() {
  echo "$(date -Is) $1"
  if [[ -n $WEBHOOK ]]; then
    curl -fsS -X POST -H 'Content-Type: application/json' \
      -d "{\"text\":\"$(hostname): $1\"}" "$WEBHOOK" >/dev/null || echo "webhook failed" >&2
  fi
}

if systemctl is-active --quiet "$SERVICE"; then
  echo "$SERVICE is running"
  exit 0
fi

notify "$SERVICE is down, restarting"
systemctl restart "$SERVICE"
sleep 3
if systemctl is-active --quiet "$SERVICE"; then
  notify "$SERVICE restarted successfully"
else
  notify "$SERVICE failed to restart"
  exit 1
fi
