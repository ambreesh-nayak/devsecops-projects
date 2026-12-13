# Website attack test (DAST with OWASP ZAP)

[![dast-zap](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/dast-zap.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/dast-zap.yml)

**The situation:** the code passes its tests and code scanners, and the running website still sends
no security headers. Only something that visits the site the way an attacker does will notice.
This pipeline starts the app, lets [OWASP ZAP](https://www.zaproxy.org) crawl and attack it, and
fails the build on any alert of risk Low or higher.

```mermaid
flowchart LR
  app[start app on localhost] --> crawl[crawl] --> attack[active attack] --> report[HTML and JSON report]
  report --> gate{any Low or higher?}
  gate -->|yes| fail[build fails]
  gate -->|no| pass[build passes]
```

## The gate is tested too

`gate-test.sh` runs the scan twice:

| Run | App | Expected |
|---|---|---|
| `HARDENED=0` | security headers and cookie flags switched off | fails: missing CSP, clickjacking and `nosniff` headers, cookie flags |
| `HARDENED=1` | all protections on | passes: only informational notes |

A scanner step that can never fail protects nothing, so the pipeline proves both outcomes.

## Run it

```bash
pip install -r requirements-dev.txt
pytest -q tests                       # 17 app tests
ZAP_SH=/path/to/zap.sh ./scan.sh      # needs Java 17+ and ZAP; report in reports/
```

## Choices and limits

- One rule is off: *HTTP Only Site*, because the test runs on localhost without TLS.
- The weak mode removes protective headers only. There is no injectable code in this project.
- The scan is not logged in, so pages behind a login would need ZAP authentication settings.
- This is a practice project. Only scan sites you own or have written permission to test.
