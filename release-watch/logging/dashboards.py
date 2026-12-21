"""Generate Grafana import files with a selectable Prometheus source."""
import json
from pathlib import Path

PANELS = {
    "compute": [
        ("CPU cores", "sum by (pod) (rate(container_cpu_usage_seconds_total{container!=\"\"}[5m]))", "cores"),
        ("Working set", "sum by (pod) (container_memory_working_set_bytes{container!=\"\"})", "bytes"),
    ],
    "health": [
        ("Ready pods", 'sum by (namespace) (kube_pod_status_ready{condition="true"})', "short"),
        ("Restarts in 15 min", "sum by (namespace) (increase(kube_pod_container_status_restarts_total[15m]))", "short"),
    ],
    "traffic": [
        ("P95", "histogram_quantile(0.95, sum by (le, job) (rate(http_request_duration_seconds_bucket[5m])))", "s"),
        ("Requests per second", "sum by (job) (rate(http_request_duration_seconds_count[5m]))", "reqps"),
    ],
}


def dashboard(name):
    source = {"type": "prometheus", "uid": "${DS_METRICS}"}
    panels = []
    for i, (title, query, unit) in enumerate(PANELS[name]):
        panels.append(dict(id=i+1, title=title, type="timeseries", datasource=source,
                           targets=[dict(expr=query, refId="A", datasource=source)],
                           gridPos=dict(x=0, y=i*9, w=24, h=9),
                           fieldConfig=dict(defaults=dict(unit=unit), overrides=[])))
    return {"title": "Release / " + name, "uid": "release-" + name, "schemaVersion": 39,
            "__inputs": [dict(name="DS_METRICS", type="datasource", pluginId="prometheus",
                              pluginName="Prometheus", label="Metrics")], "panels": panels}


if __name__ == "__main__":
    for key in PANELS:
        Path(__file__).with_name(key + ".json").write_text(json.dumps(dashboard(key), indent=2)+"\n")
