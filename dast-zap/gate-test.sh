#!/usr/bin/env bash
# Prove the gate works in both directions: a scan that never fails tells us nothing.
set -euo pipefail
cd "$(dirname "$0")"

echo "=== 1. Protections off: the scan must FAIL"
status=0
HARDENED=0 ./scan.sh || status=$?
[[ $status -eq 1 ]] || { echo "Expected ZAP exit status 1 (alerts found), got $status"; exit 1; }

echo "=== 2. Hardened app: the scan must PASS"
HARDENED=1 ./scan.sh

echo "The gate blocks the weak build and accepts the hardened one."
