#!/usr/bin/env bash
# Simple test runner for the scripts (no external test framework needed).
set -euo pipefail
cd "$(dirname "$0")/.."
PASS=0; FAIL=0
check() { if "$@"; then PASS=$((PASS+1)); echo "ok   - ${DESC}"; else FAIL=$((FAIL+1)); echo "FAIL - ${DESC}"; fi; }

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

DESC="server-health JSON output is valid"
check bash -c 'scripts/server-health.sh -c 100 -m 100 -d 100 -j | python3 -m json.tool >/dev/null'

DESC="server-health exits 1 when a threshold is breached"
check bash -c '! scripts/server-health.sh -d -1 >/dev/null'

mkdir -p "$TMP/logs"
touch -d '10 days ago' "$TMP/logs/old.log"
touch "$TMP/logs/new.log"
scripts/log-archive.sh "$TMP/logs" "$TMP/archive" 7 >/dev/null
DESC="log-archive removes old logs"; check test ! -e "$TMP/logs/old.log"
DESC="log-archive keeps recent logs"; check test -e "$TMP/logs/new.log"
DESC="log-archive creates a tarball"; check bash -c "ls $TMP/archive/logs_*.tar.gz >/dev/null"

mkdir -p "$TMP/data" && echo hello > "$TMP/data/file.txt"
for _ in 1 2 3; do scripts/backup.sh "$TMP/data" "$TMP/backups" 2 >/dev/null; sleep 1; done
DESC="backup keeps only N backups"; check test "$(find "$TMP/backups" -name '*.tar.gz' | wc -l)" -eq 2
DESC="backup checksum verifies"; check bash -c "cd $TMP/backups && sha256sum -c --quiet ./*.sha256"

DESC="user-audit runs"; check bash -c 'scripts/user-audit.sh >/dev/null'

echo "passed: $PASS  failed: $FAIL"
(( FAIL == 0 ))
