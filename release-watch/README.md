# Release Watch

Run from this directory with Python 3.11+. Each line is a request duration in milliseconds and HTTP status. Feed a fixed sample from a canary before promotion.

    printf '{"ms":300,"status":200}\n%.0s' {1..20} | python3 watch.py staging
    python3 -m unittest discover -s tests -v

Exit 0 promotes, 1 holds, 2 rejects malformed data or fewer than 20 requests. Production permits 250 ms nearest-rank p95 and 1% server errors. The example holds in prod. The limits are exercise settings.

## Delivery

Use a trusted Jenkins multibranch job with this Jenkinsfile, Gradle, Python, SonarScanner CLI and the SonarQube plugin. Register release-quality and a webhook ending in /sonarqube-webhook/. Restrict credential access to reviewed branches. Configure NEXUS_RAW_URL as the HTTPS hosted raw repository root with redeploy disabled and nexus-netrc as a Jenkins secret file. The administrator must review and accept the Nexus Community Edition EULA before use. A green gate permits main to publish a commit-addressed bundle and compare the download. CI runs the build without publishing.

## Environments

Run bash tests/environments.sh with ansible-core and jq. The three inventories target separate local build directories. Run bash tests/access.sh only on a disposable Kind cluster. It creates a namespace and checks six permissions.

In aws run terraform init and terraform test. No credentials are needed for mock plans. For a real plan use separate AWS accounts or workspaces per environment, then terraform plan -var-file=staging.tfvars -var=domain=YOUR_ZONE -var=alb_name=YOUR_ALB -var=waf_log_group_arn=YOUR_ENCRYPTED_LOG_GROUP_ARN. Require an existing HTTPS ALB with matching certificate, no previous ACL and a delegated public zone. GuardDuty and Security Hub are regional singletons. Set enable_account_controls only in the delegated GuardDuty administrator account with explicit authorization for automatic enrollment of NEW organization members after checking for existing controls. Review cost and DNS changes before applying. CI never applies.

## Observe

Set ES_URL to an HTTPS Elasticsearch endpoint and inject ES_API_KEY from the Logstash keystore. Pipe the evaluator JSON to bin/logstash -f logging/release.conf. POST logging/view.json to Kibana /api/data_views/data_view with kbn-xsrf and JSON content headers. Filter Discover on decision:hold. Preserve the evaluator exit status separately in release automation.

Import logging/compute.json, health.json and traffic.json into Grafana. Select Prometheus scraping cAdvisor, kube-state-metrics and a service exporting http_request_duration_seconds histograms. Regenerate with python3 logging/dashboards.py. logging/datadog.yaml is a Datadog Helm override requiring a pre-existing secret and instrumented workloads.

## Portability

Select cloud/azure-pipelines.yml, cloud/gitlab-ci.yml or cloud/cloudbuild.yaml as the CI configuration path, or install cloud/circle.yml as .circleci/config.yml in a checkout. Each runs the same offline tests. For Azure, authenticate the CLI with read-only access and export GROUP, CLUSTER, STORAGE and REVISION. Run bash cloud/preflight.sh azure to check AKS and the Blob release object. For GCP export PROBE, ZONE, SERVICE and REGION and run bash cloud/preflight.sh gcp to check a Compute Engine probe and Cloud Run readiness. bash tests/preflight.sh exercises six success and failure scenarios with simulated CLIs. No external pipeline is provisioned.

cloud/alarms.yaml takes an ALB suffix and SNS topic ARN. The alarm fires when at least two of three one-minute periods each see five or more target 5xx responses. tests/platform.sh checks unprivileged execution in CentOS Stream and RHEL UBI under Podman, then serves a sample result over loopback with Apache. tests/metrics.sh checks all six queries with promtool.

For a live smoke test against a dedicated Elastic lab, export ES_URL, KIBANA_URL and LOGSTASH_HOME. Set AUTH_HEADERS to the path of a private curl header file outside the checkout containing an Authorization header valid for both trusted endpoints. Run bash logging/verify.sh to check the data view, send a hold through Logstash and verify the indexed event. This writes one event. CI does not connect to external accounts. tests/tls.sh creates a short-lived local certificate and checks both valid and mismatched hostnames.

For Datadog, forward the agent OTLP HTTP receiver to loopback port 4318. Replace python3 watch.py with bash logging/trace.sh in the sample command. It emits a parent and child span with the decision and environment. This is a single-process trace. CI inspects the payload locally. bash tests/publish.sh after gradle clean bundle simulates an immutable raw store and checks duplicate rejection and corrupt downloads.
