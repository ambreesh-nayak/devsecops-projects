"""Visit-counter API backed by Redis."""
import os

import redis
from flask import Flask, jsonify

app = Flask(__name__)
r = redis.Redis(host=os.getenv("REDIS_HOST", "redis"), port=6379, decode_responses=True)


@app.route("/api/visits", methods=["POST"])
def add_visit():
    return jsonify(visits=r.incr("visits"))


@app.route("/api/visits")
def get_visits():
    return jsonify(visits=int(r.get("visits") or 0))


@app.route("/healthz")
def healthz():
    try:
        r.ping()
        return jsonify(status="ok", redis="up")
    except redis.exceptions.ConnectionError:
        return jsonify(status="degraded", redis="down"), 503


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)  # nosec B104  # inside the pod
