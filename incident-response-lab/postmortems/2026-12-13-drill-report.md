# Drill report

Run on 2026-12-13 (UTC). Faults were injected on purpose.

| Fault | Alert | Sent to | Injected | Detected after | First response | Alert cleared after | Failed requests |
|---|---|---|---|---|---|---|---|
| 40% of requests fail | HighErrorRate | oncall | 17:55:19 | 42 s | rolled back | 102 s | 865 |
| Every request takes 900 ms longer | HighLatency | ticket | 17:57:18 | 58 s | rolled back | 108 s | 0 |
| Service stops answering | ServiceDown | oncall | 17:59:22 | 40 s | rolled back | 50 s | 1950 |

Total test requests: 13405, failed: 2815.

Measured with Prometheus 2.53.0 and Alertmanager 0.27.0 running as local processes, not through Docker Compose.
