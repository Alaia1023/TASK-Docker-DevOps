# syntax=docker/dockerfile:1.7
ARG NGINX_IMAGE=nginxinc/nginx-unprivileged:1.31.7-alpine3.24

FROM debian:bookworm-slim AS flutter-build

ARG FLUTTER_VERSION=3.50.1
ARG FLUTTER_SHA256=4ad17fc8462fbcef2ba19ff4a78c0a16b7147fde1add8578e267ea62cdb92678

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        git \
        unzip \
        xz-utils \
        zip \
        libglu1-mesa \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL \
        "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
        -o /tmp/flutter.tar.xz \
    && echo "${FLUTTER_SHA256}  /tmp/flutter.tar.xz" | sha256sum -c - \
    && tar -xf /tmp/flutter.tar.xz -C /opt \
    && rm /tmp/flutter.tar.xz

ENV PATH="/opt/flutter/bin:${PATH}"
RUN git config --global --add safe.directory /opt/flutter

WORKDIR /app

COPY mobile/pubspec.yaml mobile/pubspec.lock ./

RUN flutter pub get --enforce-lockfile

COPY mobile/ ./
RUN flutter create . --platforms web

ARG API_BASE_URL=/api

RUN flutter build web \
    --release \
    --dart-define=API_BASE_URL=${API_BASE_URL}


FROM ${NGINX_IMAGE} AS runtime

ARG VERSION=local
ARG VCS_REF=unknown
LABEL org.opencontainers.image.version=$VERSION org.opencontainers.image.revision=$VCS_REF
USER root

RUN apk update \
    && apk upgrade --no-cache

USER nginx

COPY docker/nginx/default.conf /etc/nginx/conf.d/default.conf

COPY --from=flutter-build /app/build/web /usr/share/nginx/html

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD wget -q -O /dev/null http://127.0.0.1:8080/healthz || exit 1
