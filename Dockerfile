# ============================================================
# NovaPay Core Banking — Architecture Template Dockerfile
# Author  : Satyajit Sonkar <satyajitsonkar96@gmail.com>
# Purpose : Design-template container for CI/CD pipeline demo
# NOTE    : This is a MOCK image; no real application binary
#           is included. In production the base image would be
#           eclipse-temurin:21-jre-jammy (Distroless recommended
#           for minimising the CVE surface area).
# ============================================================

# ---- Stage 1: Build (mock) ----
FROM alpine:3.20 AS builder
# Simulate a build artefact
RUN echo "Mock NovaPay Banking Application binary" > /novapay-app.jar

# ---- Stage 2: Minimal Runtime ----
# alpine:3.20 ships with the latest security patches
FROM alpine:3.20

# Refresh package index and install only what is strictly required
RUN apk update && apk upgrade --no-cache && \
    apk add --no-cache openjdk21-jre-headless && \
    rm -rf /var/cache/apk/*

# Non-root user for security (CIS Benchmark & PCI-DSS Req. 7)
RUN addgroup -S novapay && adduser -S novapay -G novapay

WORKDIR /app
COPY --from=builder /novapay-app.jar .
RUN chown -R novapay:novapay /app

USER novapay

# Metadata
LABEL maintainer="Satyajit Sonkar <satyajitsonkar96@gmail.com>"
LABEL service="novapay-core"
LABEL org.opencontainers.image.description="NovaPay CI/CD architecture demo image"

EXPOSE 8080

CMD ["java", "-jar", "novapay-app.jar"]
