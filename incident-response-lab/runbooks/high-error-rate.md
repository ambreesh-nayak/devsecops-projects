# HighErrorRate (critical, pages on-call)

**Means:** more than 5% of requests returned 5xx for 30 seconds. Users are seeing errors now.

## First 5 minutes
1. Acknowledge the page.
2. Confirm it: Grafana > shop-api golden signals > Errors.
3. Check what changed: `git log -3 --oneline`, `docker compose ps`.
4. Find the cause in Kibana: Discover > saved search "shop-api: server errors", last 15 minutes.
   Look at which `url.path` fails, the `error.message`, and any `labels.fault` or release tag that
   all failing requests share. The same question from the command line:
   ```bash
   curl -s 'http://127.0.0.1:9200/filebeat-*/_search?size=0' -H 'Content-Type: application/json' -d '{
     "query": {"bool": {"filter": [{"range": {"http.response.status_code": {"gte": 500}}},
                                   {"range": {"@timestamp": {"gte": "now-15m"}}}]}},
     "aggs": {"path": {"terms": {"field": "url.path"}}, "fault": {"terms": {"field": "labels.fault"}}}}'
   ```
5. If Kibana is down too: `docker compose logs --since 10m app`.

## Fix
- If it started with a change, roll that change back first and investigate after.
- In this lab: `curl -X DELETE http://127.0.0.1:8080/fault`

## Escalate
If errors are still above 5% after 15 minutes, call the service owner.

## Close
The alert clears about a minute after the errors stop. Then write a postmortem.
