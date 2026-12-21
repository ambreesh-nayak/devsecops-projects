#!/usr/bin/env bash
# Run against a dedicated lab after configuring Logstash and the Kibana view.
set -euo pipefail
: "${ES_URL:?}" "${KIBANA_URL:?}" "${AUTH_HEADERS:?}"
get_json() {
  curl --proto '=https' --fail --silent --show-error --header "@$AUTH_HEADERS" "$1"
}
get_json "$KIBANA_URL/api/data_views" | jq -e 'any(.data_view[]; .title == "release-watch-*")'
mkdir -p build
start=$(date -u +%FT%TZ)
rc=0
printf '{"ms":321,"status":200}\n%.0s' {1..23} | python3 watch.py prod > build/hold.json || rc=$?
test "$rc" = 1
"${LOGSTASH_HOME:?}/bin/logstash" -f logging/release.conf < build/hold.json
for attempt in {1..15}; do
  if get_json "$ES_URL/release-watch-*/_search?q=decision:hold&sort=@timestamp:desc" |
    jq -e --arg start "$start" 'any(.hits.hits[]._source; .requests == 23 and .p95_ms == 321 and .environment == "prod" and (.["@timestamp"] | sub("\\.[0-9]+Z$";"Z")) >= $start)'; then
    exit 0
  fi
  sleep 2
done
exit 1
