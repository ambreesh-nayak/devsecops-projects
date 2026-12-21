set -euo pipefail
for name in compute health traffic; do
  jq '{groups:[{name:.uid,rules:[.panels[]|{record:("release:panel_"+(.id|tostring)),expr:.targets[0].expr}]}]}' "logging/$name.json" > "build/$name.yml"
done
docker run --rm --network none -v "$PWD/build:/rules:ro" --entrypoint /bin/promtool \
  prom/prometheus:v3.5.0 check rules /rules/compute.yml /rules/health.yml /rules/traffic.yml
