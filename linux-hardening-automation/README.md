# Linux hardening and automation

[![linux-hardening-automation](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/linux-hardening-automation.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/linux-hardening-automation.yml)

## Server hardening with Ansible

[`ansible/`](ansible/) turns a fresh Ubuntu server into a hardened, monitored host: key-only SSH,
no root login, UFW firewall, fail2ban, Docker, nginx and Node Exporter.

## Bash scripts

| Script | What it does |
|---|---|
| `scripts/server-health.sh` | CPU, memory and disk check. Exits 1 over a threshold; `-j` prints JSON. |
| `scripts/server-stats.sh` | One-screen snapshot of a server: load, CPU, memory, disk, top processes. |
| `scripts/user-audit.sh` | Login shells, UID 0 accounts, sudo members, empty passwords, recent logins. |
| `scripts/service-watchdog.sh` | Restarts a stopped systemd service and posts to a Slack or Teams webhook. |
| `scripts/backup.sh` | `tar.gz` backup with SHA-256 checksum, keeps the newest N. |
| `scripts/log-archive.sh` | Archives logs older than N days and applies a retention period. |
| `scripts/log-snapshot.sh` | Packs a whole log directory into `./archives`, leaving the originals. |

```bash
./scripts/server-health.sh -c 80 -m 85 -d 90
sudo ./scripts/user-audit.sh
sudo ./scripts/service-watchdog.sh nginx "$WEBHOOK_URL"
./scripts/backup.sh /etc /backup 5
./tests/run-tests.sh
```

## Checks

The pipeline runs ShellCheck, the script tests, an Ansible syntax check and ansible-lint.
