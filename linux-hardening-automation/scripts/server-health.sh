#!/usr/bin/env bash
# server-health.sh - report CPU, memory, disk and top processes; exit non-zero on threshold breach.
# Usage: server-health.sh [-c CPU%] [-m MEM%] [-d DISK%] [-j]
set -euo pipefail

CPU_MAX=85
MEM_MAX=90
DISK_MAX=90
JSON=false

usage() { echo "Usage: $0 [-c cpu_pct] [-m mem_pct] [-d disk_pct] [-j]"; }

while getopts ":c:m:d:jh" opt; do
  case "$opt" in
    c) CPU_MAX=$OPTARG ;;
    m) MEM_MAX=$OPTARG ;;
    d) DISK_MAX=$OPTARG ;;
    j) JSON=true ;;
    h) usage; exit 0 ;;
    *) usage; exit 2 ;;
  esac
done

cpu_usage() {
  # Two samples of /proc/stat, one second apart.
  local a b
  read -r -a a < <(grep '^cpu ' /proc/stat)
  sleep 1
  read -r -a b < <(grep '^cpu ' /proc/stat)
  local idle=$(( b[4] - a[4] ))
  local total=0 i
  for i in 1 2 3 4 5 6 7 8; do total=$(( total + b[i] - a[i] )); done
  (( total == 0 )) && { echo 0; return; }
  echo $(( 100 * (total - idle) / total ))
}

mem_usage() {
  awk '/MemTotal/ {t=$2} /MemAvailable/ {a=$2} END {printf "%d", (t-a)*100/t}' /proc/meminfo
}

disk_usage() {
  df -P / | awk 'NR==2 {gsub("%","",$5); print $5}'
}

CPU=$(cpu_usage)
MEM=$(mem_usage)
DISK=$(disk_usage)
STATUS=0
ALERTS=()
(( CPU > CPU_MAX )) && { ALERTS+=("cpu ${CPU}% > ${CPU_MAX}%"); STATUS=1; }
(( MEM > MEM_MAX )) && { ALERTS+=("memory ${MEM}% > ${MEM_MAX}%"); STATUS=1; }
(( DISK > DISK_MAX )) && { ALERTS+=("disk ${DISK}% > ${DISK_MAX}%"); STATUS=1; }

if $JSON; then
  printf '{"host":"%s","cpu":%d,"memory":%d,"disk":%d,"healthy":%s}\n' \
    "$(hostname)" "$CPU" "$MEM" "$DISK" "$([[ $STATUS -eq 0 ]] && echo true || echo false)"
else
  echo "== Server health: $(hostname) @ $(date -Is) =="
  echo "Uptime : $(uptime -p 2>/dev/null || uptime)"
  echo "CPU    : ${CPU}%"
  echo "Memory : ${MEM}%"
  echo "Disk / : ${DISK}%"
  echo "-- Top 5 processes by CPU --"
  ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -6
  if (( STATUS )); then printf 'ALERT: %s\n' "${ALERTS[@]}"; else echo "Status : OK"; fi
fi
exit "$STATUS"
