"""Small Flask service used to demonstrate a full DevOps pipeline."""
import os
import time

from flask import Flask, jsonify
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

app = Flask(__name__)

REQUESTS = Counter("app_requests_total", "Total HTTP requests", ["endpoint"])
LATENCY = Histogram("app_request_latency_seconds", "Request latency", ["endpoint"])
START_TIME = time.time()


@app.route("/")
def index():
    REQUESTS.labels(endpoint="/").inc()
    with LATENCY.labels(endpoint="/").time():
        return jsonify(
            service="devsecops-app",
            version=os.getenv("APP_VERSION", "dev"),
            environment=os.getenv("APP_ENV", "local"),
        )


@app.route("/health")
def health():
    REQUESTS.labels(endpoint="/health").inc()
    return jsonify(status="ok", uptime_seconds=round(time.time() - START_TIME, 2))


@app.route("/ready")
def ready():
    return jsonify(status="ready")


@app.route("/metrics")
def metrics():
    return generate_latest(), 200, {"Content-Type": CONTENT_TYPE_LATEST}


if __name__ == "__main__":
    # The container must listen on all interfaces.
    app.run(host="0.0.0.0", port=int(os.getenv("PORT", "8080")))  # nosec B104
