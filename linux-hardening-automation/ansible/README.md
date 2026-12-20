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

1. Put your server IPs in `inventories/<env>/hosts.ini` (dev, staging or prod).
2. Put your admin user and public SSH key in `group_vars/all.yml`.
3. Run `ansible all -i inventories/<env>/hosts.ini -m ping` to check the connection.

## Environments

| | dev | staging | prod |
|---|---|---|---|
| Web servers | 1 | 2 | 3 |
| Users in the `docker` group | `devops` | none | none |
| Port 9100 (node_exporter) open in UFW | yes | no, VPC only | no, VPC only |
| Site name | dev.shop.example.com | staging.shop.example.com | shop.example.com |

Settings shared by all three live in `group_vars/all.yml`; each environment's differences live in
`inventories/<env>/group_vars/all.yml`. Staging copies prod's settings, so a change is tested the
way it will run. `ansible.cfg` points at dev by default; name the others explicitly:

```bash
ansible-playbook -i inventories/staging/hosts.ini site.yml --check --diff   # preview
ansible-playbook -i inventories/prod/hosts.ini site.yml
```

Every role is idempotent: running the playbook again changes nothing unless the config changed. CI runs `ansible-lint`, and a syntax check and variable check for each environment, on every push.
