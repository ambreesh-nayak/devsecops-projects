set -euo pipefail
curl() {
  jq -e '[.resourceSpans[].scopeSpans[].spans[]] |
    length == 2 and (.[0].traceId | length) == 32 and
    .[0].traceId == .[1].traceId and .[0].spanId == .[1].parentSpanId and
    .[0].spanId != .[1].spanId and .[1].attributes[0].value.stringValue == "hold"'
}
export -f curl
rc=0
result=$(printf '{"status":503,"ms":80}\n%.0s' {1..20} | bash logging/trace.sh prod) || rc=$?
test "$rc" = 1
jq -e '.decision == "hold" and .errors == 20' <<<"$result"
