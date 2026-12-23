FROM node:26.15.0-slim

ENV TZ="Europe/London"

# the versions the mock's contract test scripts are run with
ARG SCHEMATHESIS_VERSION=4.35.3
ARG YQ_VERSION=v4.54.1

USER root

# openjdk is for the allure report, python for schemathesis, bash, jq and yq for the mock's scripts
RUN apt-get update -qq \
    && apt-get install -qqy --no-install-recommends \
    bash \
    ca-certificates \
    curl \
    jq \
    openjdk-17-jre-headless \
    python3 \
    python3-venv \
    unzip \
    zip \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

RUN curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip" \
    && unzip -q awscliv2.zip \
    && ./aws/install \
    && rm -rf awscliv2.zip aws/

RUN curl -sSfL "https://github.com/mikefarah/yq/releases/download/${YQ_VERSION}/yq_linux_amd64" -o /usr/local/bin/yq \
    && chmod +x /usr/local/bin/yq

RUN python3 -m venv /opt/schemathesis \
    && /opt/schemathesis/bin/pip install --no-cache-dir "schemathesis[allure]==${SCHEMATHESIS_VERSION}"
ENV PATH="/opt/schemathesis/bin:${PATH}"

WORKDIR /app

COPY package*.json .npmrc ./
RUN npm ci --ignore-scripts
COPY . .

ENTRYPOINT [ "./entrypoint.sh" ]

# This is downloading the linux amd64 aws cli and yq. For M1 macs build and run with the --platform=linux/amd64 argument. eg docker build . --platform=linux/amd64
