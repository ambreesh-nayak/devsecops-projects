"""Break the service on purpose, wait for the alert and the recovery, and write a report."""
import json
import os
import sys
import threading
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone

APP = os.getenv("APP_URL", "http://127.0.0.1:8080")
RESPONDER = os.getenv("RESPONDER_URL", "http://127.0.0.1:5001")
ELASTIC = os.getenv("ELASTIC_URL", "http://127.0.0.1:9200")
REPORT = os.getenv("REPORT", "drill-report.md")
SCENARIOS = [
    ("40% of requests fail", {"error_rate": 0.4}, "HighErrorRate"),
    ("Every request takes 900 ms longer", {"delay_ms": 900}, "HighLatency"),
    ("Service stops answering", {"down": True}, "ServiceDown"),
]
totals = {"requests": 0, "failed": 0}
lock = threading.Lock()


def call(url, method="GET", body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=10) as response:  # nosec B310  # fixed http URL of the local lab
        return response.read()


def traffic():
    while True:
        failed = 0
        try:
            call(APP)
        except (urllib.error.URLError, OSError):
            failed = 1
        with lock:
            totals["requests"] += 1
            totals["failed"] += failed
        time.sleep(0.1)


def wait_for_event(alert, status, since, limit=240):
    deadline = time.time() + limit
    while time.time() < deadline:
        for event in json.loads(call(RESPONDER)):
            if event["alert"] == alert and event["status"] == status and event["time"] >= since:
                return event
        time.sleep(2)
    raise TimeoutError(f"no '{status}' notification for {alert} after {limit}s")


def iso(stamp):
    return datetime.fromtimestamp(stamp, timezone.utc).isoformat()


def log_evidence(start, end):
    """Ask Elasticsearch what the request log recorded between start and end.

    This is the root-cause step: the metrics say *that* requests failed, the logs
    say *which* requests failed and *why*.
    """
    query = {
        "size": 0,
        "query": {"bool": {"filter": [
            {"term": {"service.name": "shop-api"}},
            {"range": {"@timestamp": {"gte": iso(start), "lte": iso(end)}}},
        ]}},
        "aggs": {
            "status": {"terms": {"field": "http.response.status_code"}},
            "cause": {"terms": {"field": "labels.fault", "size": 3}},
            "p95_ms": {"percentiles": {"field": "duration_ms", "percents": [95]}},
        },
    }
    call(f"{ELASTIC}/filebeat-*/_refresh", "POST")
    result = json.loads(call(f"{ELASTIC}/filebeat-*/_search", "POST", query))
    aggs = result["aggregations"]
    statuses = {str(b["key"]): b["doc_count"] for b in aggs["status"]["buckets"]}
    cause = aggs["cause"]["buckets"][0]["key"] if aggs["cause"]["buckets"] else "-"
    p95 = aggs["p95_ms"]["values"]["95.0"] or 0
    return statuses, cause, p95


def clock(stamp):
    return datetime.fromtimestamp(stamp, timezone.utc).strftime("%H:%M:%S")


def main():
    call(f"{APP}/fault", "DELETE")
    for _ in range(5):
        threading.Thread(target=traffic, daemon=True).start()
    time.sleep(20)  # healthy baseline

    rows, windows = [], []
    for title, fault, alert in SCENARIOS:
        with lock:
            failed_before = totals["failed"]
        start = time.time()
        call(f"{APP}/fault", "POST", fault)
        print(f"injected: {title}", flush=True)
        fired = wait_for_event(alert, "firing", start)
        print(f"  {alert} reached {fired['channel']} after {fired['time'] - start:.0f}s", flush=True)
        cleared = wait_for_event(alert, "resolved", fired["time"])
        print(f"  resolved after {cleared['time'] - start:.0f}s", flush=True)
        with lock:
            failed = totals["failed"] - failed_before
        windows.append((title, start, cleared["time"]))
        rows.append(f"| {title} | {alert} | {fired['channel']} | {clock(start)} "
                    f"| {fired['time'] - start:.0f} s | {fired['action']} "
                    f"| {cleared['time'] - start:.0f} s | {failed} |")
        time.sleep(15)

    time.sleep(10)  # let Filebeat ship the last lines
    log_rows = []
    for title, start, end in windows:
        statuses, cause, p95 = log_evidence(start, end)
        log_rows.append(f"| {title} | {statuses.get('200', 0)} | {statuses.get('500', 0)} "
                        f"| {statuses.get('503', 0)} | {p95:.0f} ms | {cause} |")
        print(f"  logs for '{title}': {statuses}, p95 {p95:.0f} ms, cause: {cause}", flush=True)
    if not any(log_evidence(start, end)[0] for _, start, end in windows):
        raise TimeoutError("no request logs reached Elasticsearch")

    report = [
        "# Drill report",
        "",
        f"Run on {datetime.now(timezone.utc):%Y-%m-%d} (UTC). Faults were injected on purpose.",
        "",
        "| Fault | Alert | Sent to | Injected | Detected after | First response "
        "| Alert cleared after | Failed requests |",
        "|---|---|---|---|---|---|---|---|",
        *rows,
        "",
        f"Total test requests: {totals['requests']}, failed: {totals['failed']}.",
        "",
        "## Log evidence (Elasticsearch, via Filebeat)",
        "",
        "Requests the service logged while each alert was open, and the fault label most of them carried.",
        "",
        "| Fault | 200 | 500 | 503 | p95 latency | Cause found in the logs |",
        "|---|---|---|---|---|---|",
        *log_rows,
        "",
    ]
    with open(REPORT, "w", encoding="utf-8") as out:
        out.write("\n".join(report))
    print("\n".join(report))


if __name__ == "__main__":
    try:
        main()
    except TimeoutError as error:
        sys.exit(f"drill failed: {error}")
    finally:
        try:
            call(f"{APP}/fault", "DELETE")
        except (urllib.error.URLError, OSError):
            pass
