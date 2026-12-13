"""Small HTTP service with a switch that breaks it on purpose, for incident drills."""
import random
import time

from flask import Flask, Response, jsonify, request
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

app = Flask(__name__)

REQUESTS = Counter("http_requests_total", "HTTP requests served", ["status"])
LATENCY = Histogram("http_request_duration_seconds", "Request latency in seconds")
for code in ("200", "500"):
    REQUESTS.labels(status=code)  # export both series from the start so rate() sees them

HEALTHY = {"error_rate": 0.0, "delay_ms": 0, "down": False}
fault = dict(HEALTHY)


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
    app.run(host="0.0.0.0", port=8080, threaded=True)  # nosec B104  # compose publishes on 127.0.0.1 only
