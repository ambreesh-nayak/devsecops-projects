#!/usr/bin/env bash
# elk/kibana-setup.sh - create the Kibana data view and saved searches for shop-api.
# Safe to run again: existing objects are overwritten.
set -euo pipefail
KIBANA=${KIBANA_URL:-http://127.0.0.1:5601}

echo "Waiting for Kibana at $KIBANA"
for _ in $(seq 1 60); do
  curl -fsS "$KIBANA/api/status" 2>/dev/null | grep -q '"level":"available"' && break
  sleep 5
done

kibana() {  # kibana <path> <json body>
  curl -fsS -o /dev/null -X POST "$KIBANA$1" -H 'kbn-xsrf: true' -H 'Content-Type: application/json' -d "$2"
}

kibana "/api/data_views/data_view" '{
  "override": true,
  "data_view": {"id": "shop-api-logs", "title": "filebeat-*", "name": "shop-api logs", "timeFieldName": "@timestamp"}
}'

saved_search() {  # saved_search <id> <title> <KQL query>
  kibana "/api/saved_objects/search/$1?overwrite=true" "{
    \"attributes\": {
      \"title\": \"$2\",
      \"columns\": [\"http.response.status_code\", \"url.path\", \"duration_ms\", \"labels.fault\", \"error.message\"],
      \"sort\": [[\"@timestamp\", \"desc\"]],
      \"kibanaSavedObjectMeta\": {\"searchSourceJSON\": \"{\\\"query\\\":{\\\"language\\\":\\\"kuery\\\",\\\"query\\\":\\\"$3\\\"},\\\"indexRefName\\\":\\\"kibanaSavedObjectMeta.searchSourceJSON.index\\\"}\"}
    },
    \"references\": [{\"name\": \"kibanaSavedObjectMeta.searchSourceJSON.index\", \"type\": \"index-pattern\", \"id\": \"shop-api-logs\"}]
  }"
}
saved_search shop-api-errors "shop-api: server errors" "http.response.status_code >= 500"
saved_search shop-api-slow "shop-api: slow requests" "duration_ms > 500"

echo "Kibana ready: $KIBANA/app/discover (saved searches: shop-api: server errors, shop-api: slow requests)"
