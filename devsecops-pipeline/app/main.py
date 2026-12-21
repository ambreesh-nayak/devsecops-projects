"""Small Flask service used to demonstrate a full DevOps pipeline."""
import os
import time

from flask import Flask, jsonify
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

# Read-only JSON API: every route is GET, and there are no cookies or sessions,
# so cross-site request forgery has nothing to forge.
app = Flask(__name__)  # NOSONAR python:S4502

REQUESTS = Counter("app_requests_total", "Total HTTP requests", ["endpoint"])
LATENCY = Histogram("app_request_latency_seconds", "Request latency", ["endpoint"])
START_TIME = time.time()


@app.get("/")
def index():
    REQUESTS.labels(endpoint="/").inc()
    with LATENCY.labels(endpoint="/").time():
        return jsonify(
            service="devsecops-app",
            version=os.getenv("APP_VERSION", "dev"),
            environment=os.getenv("APP_ENV", "local"),
        )


@app.get("/health")
def health():
    REQUESTS.labels(endpoint="/health").inc()
    return jsonify(status="ok", uptime_seconds=round(time.time() - START_TIME, 2))


@app.get("/ready")
def ready():
    return jsonify(status="ready")


@app.get("/metrics")
def metrics():
    return generate_latest(), 200, {"Content-Type": CONTENT_TYPE_LATEST}


if __name__ == "__main__":
    # Development server only; the container runs gunicorn instead.
    app.run(host=os.getenv("HOST", "127.0.0.1"), port=int(os.getenv("PORT", "8080")))
