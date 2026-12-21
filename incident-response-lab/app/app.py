"""Small HTTP service with a switch that breaks it on purpose, for incident drills."""
import json
import logging
import os
import random
import time
from datetime import datetime, timezone

from flask import Flask, Response, g, jsonify, request, request_finished
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

# No cookies or sessions, and compose publishes the port on 127.0.0.1 only, so a
# cross-site request from a browser has no credentials to ride on.
app = Flask(__name__)  # NOSONAR python:S4502

# One JSON line per request, to stdout and (when LOG_FILE is set) to a file that
# Filebeat ships to Elasticsearch, where Kibana can filter on every field.
access_log = logging.getLogger("access")
access_log.setLevel(logging.INFO)
access_log.propagate = False
access_log.addHandler(logging.StreamHandler())
if os.getenv("LOG_FILE"):
    access_log.addHandler(logging.FileHandler(os.environ["LOG_FILE"]))
logging.getLogger("werkzeug").setLevel(logging.WARNING)  # the JSON line replaces its access log

REQUESTS = Counter("http_requests_total", "HTTP requests served", ["status"])
LATENCY = Histogram("http_request_duration_seconds", "Request latency in seconds")
for code in ("200", "500"):
    REQUESTS.labels(status=code)  # export both series from the start so rate() sees them

HEALTHY = {"error_rate": 0.0, "delay_ms": 0, "down": False}
fault = dict(HEALTHY)


def active_faults():
    return [f"{key}={value}" for key, value in fault.items() if value != HEALTHY[key]]


@app.before_request
def start_timer():
    g.start = time.perf_counter()


def log_request(sender, response, **extra):
    """Write the access log line once Flask has sent the response."""
    if request.path == "/metrics":
        return  # scraped every few seconds, not worth a log line
    status = response.status_code
    # Field names follow the Elastic Common Schema, so they fit Filebeat's index template.
    entry = {
        "@timestamp": datetime.now(timezone.utc).isoformat(timespec="milliseconds"),
        "service.name": "shop-api",
        "log.level": "error" if status >= 500 else "info",
        "http.request.method": request.method,
        "url.path": request.path,
        "http.response.status_code": status,
        "duration_ms": round((time.perf_counter() - g.start) * 1000, 1),
    }
    faults = active_faults()
    if faults:
        # In a real service this would be a release tag or feature flag; here it is the
        # injected fault. Kept on every request so slow-but-successful ones carry it too.
        entry["labels.fault"] = ", ".join(faults)
    if status >= 500:
        entry["error.message"] = "injected fault: " + ", ".join(faults) if faults else "unknown"
    access_log.info(json.dumps(entry))


request_finished.connect(log_request, app)


@app.get("/")
def index():
    if fault["down"]:
        return jsonify(status="down"), 503  # not counted: a dead process counts nothing
    with LATENCY.time():
        time.sleep(fault["delay_ms"] / 1000)
        status = 500 if random.random() < fault["error_rate"] else 200  # nosec B311  # fault injection, not security
    REQUESTS.labels(status=str(status)).inc()
    return jsonify(status=status), status


@app.get("/metrics")
def metrics():
    if fault["down"]:
        return "down", 503  # makes Prometheus record up == 0
    return Response(generate_latest(), content_type=CONTENT_TYPE_LATEST)


@app.post("/fault")
def set_fault():
    body = request.get_json(force=True)
    fault.update({key: body[key] for key in HEALTHY if key in body})
    return jsonify(fault)


@app.delete("/fault")
def clear_fault():
    fault.update(HEALTHY)
    return jsonify(fault)


if __name__ == "__main__":
    # The image sets HOST=0.0.0.0 so other containers can reach it; compose publishes
    # the port on 127.0.0.1 only. Run directly, it stays on the loopback interface.
    app.run(host=os.getenv("HOST", "127.0.0.1"), port=8080, threaded=True)
