# HighErrorRate (critical, pages on-call)

**Means:** more than 5% of requests returned 5xx for 30 seconds. Users are seeing errors now.

## First 5 minutes
1. Acknowledge the page.
2. Confirm it: Grafana > shop-api golden signals > Errors.
3. Check what changed: `git log -3 --oneline`, `docker compose ps`.
4. Read the errors: `docker compose logs --since 10m app`.

## Fix
- If it started with a change, roll that change back first and investigate after.
- In this lab: `curl -X DELETE http://127.0.0.1:8080/fault`

## Escalate
If errors are still above 5% after 15 minutes, call the service owner.

## Close
The alert clears about a minute after the errors stop. Then write a postmortem.
