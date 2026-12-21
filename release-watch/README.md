# Release Watch

Run from this directory with Python 3.11+. Each line is a request duration in milliseconds and HTTP status. Feed a fixed sample from a canary before promotion.

    printf '{"ms":300,"status":200}\n%.0s' {1..20} | python3 watch.py staging
    python3 -m unittest discover -s tests -v

Exit 0 promotes, 1 holds, 2 rejects malformed data or fewer than 20 requests. Production permits 250 ms nearest-rank p95 and 1% server errors. The example holds in prod. The limits are exercise settings.

## Delivery

Use a trusted Jenkins multibranch job with this Jenkinsfile, Gradle, Python, SonarScanner CLI and the SonarQube plugin. Register release-quality and a webhook ending in /sonarqube-webhook/. Restrict credential access to reviewed branches. Configure NEXUS_RAW_URL as the HTTPS hosted raw repository root with redeploy disabled and nexus-netrc as a Jenkins secret file. The administrator must review and accept the Nexus Community Edition EULA before use. A green gate permits main to publish a commit-addressed bundle and compare the download. CI runs the build without publishing.

## Environments

Run bash tests/environments.sh with ansible-core and jq. The three inventories target separate local build directories. Run bash tests/access.sh only on a disposable Kind cluster. It creates a namespace and checks six permissions.

In aws run terraform init and terraform test. No credentials are needed for mock plans. For a real plan use separate AWS accounts or workspaces per environment, then terraform plan -var-file=staging.tfvars -var=domain=YOUR_ZONE -var=alb_name=YOUR_ALB. Require an existing HTTPS ALB with matching certificate, no previous ACL and a delegated public zone. GuardDuty and Security Hub are regional singletons. Set enable_account_controls only in a designated owner state after checking for existing controls. Review cost and DNS changes before applying. CI never applies.

## Observe

Set ES_URL to an HTTPS Elasticsearch endpoint and inject ES_API_KEY from the Logstash keystore. Pipe the evaluator JSON to bin/logstash -f logging/release.conf. POST logging/view.json to Kibana /api/data_views/data_view with kbn-xsrf and JSON content headers. Filter Discover on decision:hold. Preserve the evaluator exit status separately in release automation.

Import logging/compute.json, health.json and traffic.json into Grafana. Select Prometheus scraping cAdvisor, kube-state-metrics and a service exporting http_request_duration_seconds histograms. Regenerate with python3 logging/dashboards.py. logging/datadog.yaml is a Datadog Helm override requiring a pre-existing secret and instrumented workloads.
