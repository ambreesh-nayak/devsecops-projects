# Ansible Server Setup

Turns a fresh Ubuntu server into a hardened, monitored host ready to run containers, with one command.

```bash
ansible-galaxy collection install -r requirements.yml
ansible-playbook site.yml --check --diff   # dry run
ansible-playbook site.yml                  # apply
```

## Roles

| Role | What it configures |
|---|---|
| `common` | Package updates, base tools, timezone, admin users with SSH keys, SSH hardening (no root login, no passwords), UFW firewall, fail2ban |
| `docker` | Docker Engine and the Compose plugin from Docker's official repository, users added to the `docker` group |
| `nginx` | Reverse proxy to the app on port 8080, security headers, a status endpoint |
| `node_exporter` | Prometheus Node Exporter as a systemd service on port 9100 |

## Configure

1. Put your server IPs in `inventory/hosts.ini`.
2. Put your admin user and public SSH key in `group_vars/all.yml`.
3. Run `ansible all -m ping` to check the connection.

Every role is idempotent: running the playbook again changes nothing unless the config changed. CI runs `ansible-lint` and a syntax check on every push.
