"""Turn a bounded release sample into one log event and a deploy decision."""
import json
import math
import sys

LIMITS = {"dev": (500, 5), "staging": (350, 2), "prod": (250, 1)}


def decide(environment, samples):
    latency_limit, error_limit = LIMITS[environment]
    times = []
    failures = 0
    for row in samples:
        status, ms = row["status"], row["ms"]
        if type(status) is not int or not 100 <= status <= 599:
            raise ValueError("invalid HTTP status")
        if type(ms) is not int or not 0 <= ms <= 600000:
            raise ValueError("invalid latency")
        times.append(ms)
        failures += status >= 500
    size = len(times)
    if size < 20:
        raise ValueError("need at least 20 observations")
    p95 = sorted(times)[math.ceil(size * 0.95) - 1]
    allowed = p95 <= latency_limit and failures * 100 <= size * error_limit
    return dict(environment=environment, requests=size, errors=failures,
                p95_ms=p95, decision="promote" if allowed else "hold")


def main(args, stream):
    try:
        if len(args) != 1:
            raise ValueError("one environment required")
        event = decide(args[0], (json.loads(line) for line in stream))
    except (ValueError, KeyError, TypeError):
        print("Invalid environment or sample", file=sys.stderr)
        return 2
    print(json.dumps(event, sort_keys=True))
    return 0 if event["decision"] == "promote" else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:], sys.stdin))
