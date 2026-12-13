#!/usr/bin/env bash
# user-audit.sh - security audit of local accounts: sudo users, empty passwords, UID 0, login shells.
set -euo pipefail

echo "== Users with a login shell =="
awk -F: '$7 !~ /(nologin|false)$/ {print "  " $1 " (uid " $3 ", shell " $7 ")"}' /etc/passwd

echo "== Accounts with UID 0 =="
awk -F: '$3 == 0 {print "  " $1}' /etc/passwd

echo "== Members of sudo/wheel =="
for g in sudo wheel; do
  members=$(getent group "$g" | cut -d: -f4 || true)
  [[ -n ${members:-} ]] && echo "  $g: $members"
done

echo "== Accounts with empty passwords =="
if [[ -r /etc/shadow ]]; then
  awk -F: '$2 == "" {print "  WARNING: " $1}' /etc/shadow
else
  echo "  (run as root to check /etc/shadow)"
fi

echo "== Last 5 logins =="
last -n 5 2>/dev/null || echo "  (last not available)"
