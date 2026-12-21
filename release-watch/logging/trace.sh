#!/usr/bin/env bash
# Run the evaluator and emit a parent and child span in OTLP/HTTP JSON.
set -euo pipefail
trace=$(openssl rand -hex 16)
parent=$(openssl rand -hex 8)
child=$(openssl rand -hex 8)
start=$(date +%s%N)
rc=0
event=$(python3 watch.py "$@" ) || rc=$?
if (( rc > 1 )); then exit "$rc"; fi
finish=$(date +%s%N)
jq -n --arg trace "$trace" --arg parent "$parent" --arg child "$child" \
  --arg start "$start" --arg end "$finish" --argjson event "$event" '
  def span($id;$name): {traceId:$trace,spanId:$id,name:$name,kind:1,
    startTimeUnixNano:$start,endTimeUnixNano:$end,
    attributes:[{key:"release.decision",value:{stringValue:$event.decision}}]};
  def service($name;$span): {resource:{attributes:[
    {key:"service.name",value:{stringValue:$name}},
    {key:"deployment.environment.name",value:{stringValue:$event.environment}}]},
    scopeSpans:[{spans:[$span]}]};
  {resourceSpans:[
    service("release-watch";span($parent;"release.check")),
    service("release-watch";span($child;"evaluate.sample")+{parentSpanId:$parent})
  ]}' | curl --fail --silent --show-error --max-time 5 --noproxy '*' \
    -H 'Content-Type: application/json' --data-binary @- http://127.0.0.1:4318/v1/traces >/dev/null
echo "$event"
exit "$rc"
