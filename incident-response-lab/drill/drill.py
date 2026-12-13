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


def clock(stamp):
    return datetime.fromtimestamp(stamp, timezone.utc).strftime("%H:%M:%S")


def main():
    call(f"{APP}/fault", "DELETE")
    for _ in range(5):
        threading.Thread(target=traffic, daemon=True).start()
    time.sleep(20)  # healthy baseline

    rows = []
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
        rows.append(f"| {title} | {alert} | {fired['channel']} | {clock(start)} "
                    f"| {fired['time'] - start:.0f} s | {fired['action']} "
                    f"| {cleared['time'] - start:.0f} s | {failed} |")
        time.sleep(15)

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
