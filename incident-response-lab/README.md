# Incident response lab

[![incident-response-lab](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/incident-response-lab.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/incident-response-lab.yml)

A small service that I can break on purpose, to practise the on-call loop: detect, page, respond,
write it up. This is a lab. It has never handled production traffic.

```mermaid
flowchart LR
  drill[drill.py] -->|injects a fault, sends traffic| app[shop-api]
  prom[Prometheus] -->|scrapes| app
  prom -->|alert rules| am[Alertmanager]
  am -->|critical: page / warning: ticket| resp[responder]
  resp -->|rolls the fault back| app
  graf[Grafana] --> prom
```

| Alert | Condition (for 30 s) | Goes to |
|---|---|---|
| ServiceDown | service cannot be scraped | on-call page |
| HighErrorRate | more than 5% of requests fail | on-call page |
| HighLatency | p95 latency above 500 ms | ticket |

ServiceDown silences the other two, so one outage sends one page.

## Run it

```bash
cp .env.example .env            # then set GRAFANA_ADMIN_PASSWORD
docker compose up -d --build
python3 drill/drill.py          # about 6 minutes, writes drill-report.md
```

Grafana: http://127.0.0.1:3000 (dashboard "shop-api golden signals"). All ports listen on
127.0.0.1 only, because the fault endpoint has no authentication.

Test the alert rules alone:

```bash
docker run --rm -v "$PWD/monitoring:/m:ro" -w /m --entrypoint promtool prom/prometheus:v2.53.0 test rules alerts.test.yml
```

## What is here

- `runbooks/`: first steps, fix and escalation for each alert
- `postmortems/`: template, one drill postmortem and a measured drill report
- The pipeline tests the alert rules, scans both images, then runs the whole drill

## Limits

- "Page" and "ticket" are webhooks into the responder, not PagerDuty or Jira.
- "Roll back" means switching the injected fault off.
- Alert windows are short so that a drill is quick.
