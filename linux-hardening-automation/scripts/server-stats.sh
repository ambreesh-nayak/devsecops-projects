#!/usr/bin/env bash
# server-stats.sh - quick health snapshot of a Linux server.
set -u

section() { printf '\n== %s ==\n' "$1"; }

# Prints "idle total" CPU ticks from /proc/stat.
read_cpu() {
  awk '/^cpu /{idle=$5+$6; total=0; for (i=2; i<=9; i++) total+=$i; print idle, total}' /proc/stat
}

section "System"
# shellcheck source=/dev/null
( . /etc/os-release 2>/dev/null && echo "OS:     ${PRETTY_NAME:-unknown}" )
echo "Uptime: $(uptime -p 2>/dev/null || echo unknown)"
echo "Load:   $(cut -d' ' -f1-3 /proc/loadavg)"

section "CPU usage (1 second sample)"
read -r idle1 total1 < <(read_cpu)
sleep 1
read -r idle2 total2 < <(read_cpu)
awk -v i=$((idle2 - idle1)) -v t=$((total2 - total1)) \
  'BEGIN { printf "%.1f%%\n", (t ? 100 * (t - i) / t : 0) }'

section "Memory"
free -h
free | awk '/^Mem:/ { printf "Used: %.1f%%\n", $3 / $2 * 100 }'

section "Disk (all real filesystems)"
df -h --total -x tmpfs -x devtmpfs 2>/dev/null |
  awk '/^total/ { print "Used: " $3 ", Free: " $4 " (" $5 " used)" }'

section "Top 5 processes by CPU"
ps -eo pid,user,%cpu,%mem,comm --sort=-%cpu | head -n 6

section "Top 5 processes by memory"
ps -eo pid,user,%cpu,%mem,comm --sort=-%mem | head -n 6

section "Logged-in users"
who

section "Failed SSH password attempts"
if [ -r /var/log/auth.log ]; then
  grep -c "Failed password" /var/log/auth.log
else
  echo "/var/log/auth.log is not readable (try sudo, or journalctl -u ssh)"
fi
