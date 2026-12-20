"""Check that Grafana loaded every dashboard in grafana/dashboards and that every panel's
query runs without an error. Run after the drill, when there is data to show.

Usage: GRAFANA_ADMIN_PASSWORD=... python3 grafana/check_dashboards.py
"""
import base64
import json
import os
import pathlib
import sys
import urllib.error
import urllib.request

GRAFANA = os.getenv("GRAFANA_URL", "http://127.0.0.1:3000")
AUTH = "Basic " + base64.b64encode(
    f"admin:{os.environ['GRAFANA_ADMIN_PASSWORD']}".encode()).decode()
OPENER = urllib.request.build_opener(urllib.request.ProxyHandler({}))  # localhost, no proxy


def grafana(path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(GRAFANA + path, data=data, headers={
        "Authorization": AUTH, "Content-Type": "application/json"})
    with OPENER.open(req, timeout=30) as response:
        return json.load(response)


def main():
    files = sorted(pathlib.Path(__file__).parent.glob("dashboards/*.json"))
    loaded = {d["uid"] for d in grafana("/api/search?type=dash-db")}
    failures = 0
    for file in files:
        dashboard = json.loads(file.read_text())
        if dashboard["uid"] not in loaded:
            print(f"FAIL {dashboard['title']}: not loaded by Grafana")
            failures += 1
            continue
        for panel in dashboard["panels"]:
            queries = [dict(t, datasource=panel["datasource"], intervalMs=15000,
                            maxDataPoints=100) for t in panel["targets"]]
            try:
                result = grafana("/api/ds/query",
                                 {"queries": queries, "from": "now-1h", "to": "now"})
                errors = [r["error"] for r in result["results"].values() if r.get("error")]
            except urllib.error.HTTPError as error:
                errors = [error.read().decode()[:200]]
            status = "FAIL" if errors else "ok  "
            failures += bool(errors)
            print(f"{status} {dashboard['title']} / {panel['title']} {' '.join(errors)}")
    print(f"{len(files)} dashboards checked, {failures} failure(s)")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
