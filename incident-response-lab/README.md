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
  app -->|JSON request log| fb[Filebeat]
  fb --> es[Elasticsearch]
  kib[Kibana] --> es
  drill -->|root cause query| es
```

| Alert | Condition (for 30 s) | Goes to |
|---|---|---|
| ServiceDown | service cannot be scraped | on-call page |
| HighErrorRate | more than 5% of requests fail | on-call page |
| HighLatency | p95 latency above 500 ms | ticket |

ServiceDown silences the other two, so one outage sends one page.

## Logs and root cause (ELK)

Metrics say *that* something broke; logs say *what*. The service writes one JSON line per request,
with Elastic Common Schema field names (`http.response.status_code`, `url.path`, `duration_ms`,
`error.message`, and `labels.fault` while a fault is active). Filebeat ships the file to
Elasticsearch and Kibana searches it.

After each scenario the drill queries Elasticsearch for the alert's time window and writes what the
logs show next to what the alerts showed. From the [20 Dec run](postmortems/2026-12-20-drill-report-elk.md):

| Fault | 500 logged | 503 logged | p95 latency | Cause found in the logs |
|---|---|---|---|---|
| 40% of requests fail | 802 | 0 | 1 ms | error_rate=0.4 |
| Every request takes 900 ms longer | 0 | 0 | 900 ms | delay_ms=900 |
| Service stops answering | 0 | 1926 | 0 ms | down=True |

The 802 server errors in Elasticsearch match the 802 failed requests the drill counted itself.

`elk/kibana-setup.sh` creates a "shop-api logs" data view and two saved searches,
"shop-api: server errors" and "shop-api: slow requests".

## Run it

```bash
cp .env.example .env            # then set GRAFANA_ADMIN_PASSWORD
docker compose up -d --build
./elk/kibana-setup.sh           # data view and saved searches, once Kibana is up
python3 drill/drill.py          # about 6 minutes, writes drill-report.md
```

Grafana: http://127.0.0.1:3000, with five dashboards provisioned from `grafana/dashboards/`:

| Dashboard | Shows |
|---|---|
| shop-api golden signals | Traffic, error share, p95 latency |
| shop-api SLO and error budget | 99.5% availability SLO, budget left, 5 min and 1 h burn rates, latency SLI |
| Alerts and on-call overview | Alerts firing, pages and tickets sent, failed notifications, targets up |
| shop-api logs (Elasticsearch) | Requests by status from the logs, p95 from the logs, errors by cause, latest errors |
| Prometheus health | Scrape time, ingestion rate, series, rule evaluation time and failures |

The pipeline checks that all five load and that every panel's query runs after the drill
(`grafana/check_dashboards.py`). Kibana: http://127.0.0.1:5601
(Discover > "shop-api: server errors"). Elasticsearch needs about 1 GB of memory. All ports listen on
127.0.0.1 only, because the fault endpoint has no authentication.

Test the alert rules alone:

```bash
docker run --rm -v "$PWD/monitoring:/m:ro" -w /m --entrypoint promtool prom/prometheus:v2.53.0 test rules alerts.test.yml
```

## What is here

- `runbooks/`: first steps, fix and escalation for each alert
- `postmortems/`: template, one drill postmortem and a measured drill report
- `elk/`: Filebeat config and the Kibana setup script
- The pipeline tests the alert rules, scans both images, then runs the whole drill with ELK

## Limits

- "Page" and "ticket" are webhooks into the responder, not PagerDuty or Jira.
- "Roll back" means switching the injected fault off.
- Alert windows are short so that a drill is quick.
- Elasticsearch and Kibana run without login or TLS, bound to 127.0.0.1. A shared setup needs
  `xpack.security.enabled: true`, TLS and a Filebeat API key.
