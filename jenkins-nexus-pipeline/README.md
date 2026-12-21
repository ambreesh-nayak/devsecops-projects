# Jenkins and Nexus release pipeline

[![jenkins-nexus-pipeline](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/jenkins-nexus-pipeline.yml/badge.svg)](https://github.com/ambreesh-nayak/devsecops-projects/actions/workflows/jenkins-nexus-pipeline.yml)

A Jenkins controller that is fully configured as code, building the
[SecureCloud Spring Boot service](../securecloud-enterprise/app) and publishing each release to a
Sonatype Nexus Maven repository.

```mermaid
flowchart LR
  repo[this repository] -->|git| jenkins[Jenkins job securecloud-release]
  jenkins --> v[set version 1.0.BUILD]
  v --> b[mvn verify + JUnit report]
  b --> t[Trivy gate on the jar]
  t --> p[mvn deploy]
  p --> nexus[(Nexus maven-releases)]
  p --> c[check Nexus has the jar]
```

| File | What it does |
|---|---|
| `Jenkinsfile` | Declarative pipeline: version, build and test, Trivy gate, publish, verify |
| `jenkins/Dockerfile` | Jenkins LTS (JDK 21) with Maven, Trivy and the plugins baked in |
| `jenkins/plugins.txt` | Plugins, installed at image build time |
| `jenkins/casc.yaml` | Configuration as code: admin user, no sign-up, no anonymous access, CSRF crumbs, the Nexus credential and the job itself (Job DSL) |
| `maven-settings.xml` | Maven server entry that reads the Nexus user and password from the environment; no secret in the file |
| `scripts/nexus-setup.sh` | Sets the Nexus admin password and turns anonymous access off |
| `scripts/run-pipeline.sh` | Starts the job through the Jenkins API (with a CSRF crumb), waits and prints the log |

Nothing is set up by clicking in the UI. Rebuild the image to change Jenkins.

## Pipeline stages

1. **Version**: each build is `1.0.<build number>`, because Nexus refuses to overwrite a release.
2. **Build and test**: `mvn verify`; JUnit results are published to the build page.
3. **Vulnerability gate**: Trivy scans the built jar and fails on any high or critical flaw that
   has a fix.
4. **Publish to Nexus**: `mvn deploy` to `maven-releases`, with the `nexus-deployer` credential
   injected by `withCredentials` (masked in the log).
5. **Verify in Nexus**: the Nexus search API must return the new jar.

## Run it

```bash
cp .env.example .env                 # set JENKINS_ADMIN_PASSWORD and NEXUS_PASSWORD
docker compose --profile nexus up -d --build
./scripts/nexus-setup.sh             # sets the Nexus password, turns anonymous access off
./scripts/run-pipeline.sh            # or open http://127.0.0.1:8090 and press Build
```

Nexus Community Edition accepts uploads only after someone accepts its End User License
Agreement. `nexus-setup.sh` tells you if that is still needed; open http://127.0.0.1:8081, sign in
as `admin`, read it and accept it if you agree. Nothing here accepts it for you.

Jenkins builds the `main` branch of this repository from your disk. Set `PIPELINE_BRANCH` in `.env`
to build another local branch.

## In CI

The `jenkins-nexus-pipeline` workflow builds the Jenkins image, starts it and runs the real job
against the pushed commit with `PUBLISH=false`, so the build, tests and Trivy gate run inside
Jenkins on every change. The two Nexus stages need the licence decision above, so they run locally.

## Limits

- Jobs run on the controller's own executors. A shared Jenkins would use agents instead.
- Plugin versions are resolved at build time, not pinned.
