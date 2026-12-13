"""Receives Alertmanager webhooks, keeps an incident log and runs the first response."""
import json
import os
import time
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

APP_URL = os.getenv("APP_URL", "http://app:8080")
AUTO_REMEDIATE = os.getenv("AUTO_REMEDIATE", "true") == "true"
LOG_FILE = os.getenv("INCIDENT_LOG", "incidents.jsonl")
PORT = int(os.getenv("PORT", "5001"))
events = []


def rollback():
    """In this lab, rolling back means switching the injected fault off."""
    req = urllib.request.Request(f"{APP_URL}/fault", method="DELETE")
    urllib.request.urlopen(req, timeout=5).close()  # nosec B310  # fixed http URL from config


def handle(channel, payload):
    for alert in payload.get("alerts", []):
        event = {
            "time": time.time(),
            "channel": channel,
            "alert": alert["labels"]["alertname"],
            "severity": alert["labels"].get("severity", "unknown"),
            "status": alert["status"],
            "runbook": alert.get("annotations", {}).get("runbook", ""),
            "action": "none",
        }
        if AUTO_REMEDIATE and alert["status"] == "firing":
            try:
                rollback()
                event["action"] = "rolled back"
            except OSError as error:
                event["action"] = f"rollback failed: {error}"
        events.append(event)
        line = json.dumps(event)
        print(line, flush=True)
        with open(LOG_FILE, "a", encoding="utf-8") as log:
            log.write(line + "\n")


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        handle(self.path.strip("/"), json.loads(self.rfile.read(length)))
        self.send_response(204)
        self.end_headers()

    def do_GET(self):
        body = json.dumps(events).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()  # nosec B104  # inside the container
