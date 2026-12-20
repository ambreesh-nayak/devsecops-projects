# HighLatency (warning, opens a ticket)

**Means:** the slowest 5% of requests took more than 500 ms for 30 seconds. The service works but is slow.

## Checks
1. Grafana > Latency (p95) and Traffic. Did traffic rise at the same time?
2. `docker stats` to look for CPU or memory pressure.
3. Kibana > saved search "shop-api: slow requests" (`duration_ms > 500`): which `url.path` is slow,
   and do the slow requests share a `labels.fault` or release tag?

## Fix
- Traffic spike: add replicas.
- Started with a change: roll it back.
- In this lab: `curl -X DELETE http://127.0.0.1:8080/fault`

## Escalate
Raise to critical and page on-call if errors start rising too.
