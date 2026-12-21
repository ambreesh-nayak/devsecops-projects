<!-- Measured locally on 20 Dec 2026 with the ELK stack added. -->
# Drill report

Run on 2026-12-20 (UTC). Faults were injected on purpose.

| Fault | Alert | Sent to | Injected | Detected after | First response | Alert cleared after | Failed requests |
|---|---|---|---|---|---|---|---|
| 40% of requests fail | HighErrorRate | oncall | 21:56:43 | 42 s | rolled back | 102 s | 802 |
| Every request takes 900 ms longer | HighLatency | ticket | 21:58:40 | 60 s | rolled back | 100 s | 0 |
| Service stops answering | ServiceDown | oncall | 22:00:36 | 39 s | rolled back | 49 s | 1925 |

Total test requests: 13300, failed: 2727.

## Log evidence (Elasticsearch, via Filebeat)

Requests the service logged while each alert was open, and the fault label most of them carried.

| Fault | 200 | 500 | 503 | p95 latency | Cause found in the logs |
|---|---|---|---|---|---|
| 40% of requests fail | 4143 | 802 | 0 | 1 ms | error_rate=0.4 |
| Every request takes 900 ms longer | 2225 | 0 | 0 | 900 ms | delay_ms=900 |
| Service stops answering | 487 | 0 | 1926 | 0 ms | down=True |
