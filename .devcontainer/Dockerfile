# Awesome Job Board — dev toolchain image (Dev Container `app` profile)
# Pinned versions so a review run months later behaves the same (deployment.md §1.2).
# Java 21 comes from the base image; Node LTS is added by a Dev Container feature.
FROM mcr.microsoft.com/devcontainers/java:1-21-bookworm

ARG TARGETARCH
ARG BALLERINA_VERSION=2201.12.7
ARG FLYWAY_VERSION=10.20.1
ARG APICTL_VERSION=4.4.0

ENV DEBIAN_FRONTEND=noninteractive

# OS packages: PostgreSQL client (psql, pg_dump), utilities
# (The base image ships a Yarn apt source whose signing key has expired; Yarn comes
#  with Node via corepack instead, so drop that source.)
RUN rm -f /etc/apt/sources.list.d/yarn.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends postgresql-client unzip jq make \
 && rm -rf /var/lib/apt/lists/*

# Ballerina — platform-independent zip (no arm64 .deb is published; this works on
# Apple Silicon and x86_64 alike and runs on the image's Java 21).
RUN curl -fsSL -o /tmp/bal.zip \
      "https://dist.ballerina.io/downloads/${BALLERINA_VERSION}/ballerina-${BALLERINA_VERSION}-swan-lake.zip" \
 && unzip -q /tmp/bal.zip -d /opt \
 && mv "/opt/ballerina-${BALLERINA_VERSION}-swan-lake" /opt/ballerina \
 && chmod +x /opt/ballerina/bin/bal \
 && ln -s /opt/ballerina/bin/bal /usr/local/bin/bal \
 && rm /tmp/bal.zip

# Flyway CLI (no bundled JRE; uses Java 21)
RUN curl -fsSL "https://repo1.maven.org/maven2/org/flywaydb/flyway-commandline/${FLYWAY_VERSION}/flyway-commandline-${FLYWAY_VERSION}.tar.gz" \
      | tar -xz -C /opt \
 && ln -s "/opt/flyway-${FLYWAY_VERSION}/flyway" /usr/local/bin/flyway

# WSO2 apictl (API Manager CLI) — used from Milestone 3 to import apis/ into APIM
RUN ARCH="${TARGETARCH:-amd64}" \
 && curl -fsSL "https://github.com/wso2/product-apim-tooling/releases/download/v${APICTL_VERSION}/apictl-${APICTL_VERSION}-linux-${ARCH}.tar.gz" \
      | tar -xz -C /opt \
 && ln -s /opt/apictl/apictl /usr/local/bin/apictl

ENV BALLERINA_HOME=/opt/ballerina
