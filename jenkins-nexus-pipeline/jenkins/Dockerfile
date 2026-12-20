# Jenkins controller with Maven, Trivy and its plugins and configuration baked in.
FROM aquasec/trivy:0.77.0 AS trivy

FROM jenkins/jenkins:2.580.3-lts-jdk21
USER root
RUN apt-get update \
 && apt-get upgrade -y --no-install-recommends \
 && apt-get install -y --no-install-recommends maven \
 && rm -rf /var/lib/apt/lists/* \
 # The repository is mounted from the host, owned by another user.
 && git config --system --add safe.directory '*'
COPY --from=trivy /usr/local/bin/trivy /usr/local/bin/trivy

USER jenkins
COPY plugins.txt /usr/share/jenkins/ref/plugins.txt
RUN jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt
COPY casc.yaml /var/jenkins_conf/casc.yaml
ENV CASC_JENKINS_CONFIG=/var/jenkins_conf/casc.yaml \
    JAVA_OPTS="-Djenkins.install.runSetupWizard=false -Dhudson.plugins.git.GitSCM.ALLOW_LOCAL_CHECKOUT=true"
HEALTHCHECK --interval=15s --timeout=5s --start-period=60s --retries=20 \
  CMD curl -fsS -o /dev/null http://localhost:8080/login || exit 1
