# ServiceDown (critical, pages on-call)

**Means:** Prometheus could not read the service for 30 seconds. Assume it is down for users.

## First 5 minutes
1. Acknowledge the page.
2. `docker compose ps app` : is the container running or restarting?
3. `curl -i http://127.0.0.1:8080/metrics`
4. `docker compose logs --tail 100 app`

## Fix
- Container stopped: `docker compose up -d app`
- Crash loop after a change: roll the change back.
- In this lab: `curl -X DELETE http://127.0.0.1:8080/fault`

## Escalate
If it is not back within 10 minutes, call the service owner.
