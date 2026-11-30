# TASK Docker Delivery - Claims Index

## 1. Purpose

This document maps each Docker delivery claim to its verification method,
supporting evidence, result, and known limitations.

Results are based on recorded implementation and test evidence.
A configured control is not considered fully verified unless a corresponding
test or inspection has been recorded.

## 2. Claims and Verification

| ID | Claim | Verification method | Evidence | Result |
|---|---|---|---|---|
| C-01 | API and Web images use multi-stage Docker builds. | Inspect Dockerfiles and successful image builds. | `backend/Dockerfile`, `docker/nginx/Dockerfile`, `docs/evidence/GHCR_RELEASE_20261129.md` | PASS |
| C-02 | API container runs as a non-root user. | Inspect runtime Dockerfile user configuration. | `backend/Dockerfile` | PASS |
| C-03 | Nginx container runs as an unprivileged user. | Inspect runtime image configuration and Dockerfile. | `docker/nginx/Dockerfile` | PASS |
| C-04 | Application services use PostgreSQL with persistent storage. | Inspect Compose configuration and database persistence test. | `compose.yaml`, `docs/evidence/DOCKER_PERSISTENCE_20261130.md` | PASS |
| C-05 | PostgreSQL is isolated on an internal backend network. | Inspect resolved Compose network configuration. | `compose.yaml`, `docs/evidence/DOCKER_RUNTIME_HEALTHCHECK_20261130.md` | PASS |
| C-06 | The web service is published only on localhost. | Inspect resolved Compose port binding. | `compose.yaml`, `docs/evidence/DOCKER_RUNTIME_HEALTHCHECK_20261130.md` | PASS |
| C-07 | Liveness remains healthy when PostgreSQL is unavailable. | Stop PostgreSQL and request `/healthz`. | `docs/evidence/DOCKER_RUNTIME_HEALTHCHECK_20261130.md` | PASS |
| C-08 | Readiness fails when PostgreSQL is unavailable and recovers when PostgreSQL returns. | Stop and restart PostgreSQL; request `/readyz`. | `docs/evidence/DOCKER_RUNTIME_HEALTHCHECK_20261130.md` | PASS |
| C-09 | The version endpoint reports application version and Git SHA. | Build image with version arguments and request `/version`. | `docs/evidence/DOCKER_RUNTIME_HEALTHCHECK_20261130.md` | PASS |
| C-10 | Compose services have configured CPU and memory limits. | Inspect resolved Compose configuration. | `compose.yaml`, `docs/evidence/DOCKER_RUNTIME_HEALTHCHECK_20261130.md` | PASS |
| C-11 | PostgreSQL data survives container recreation. | Recreate database container and verify existing data. | `docs/evidence/DOCKER_PERSISTENCE_20261130.md` | PASS |
| C-12 | A PostgreSQL custom-format backup can be created and checksum-verified. | Run backup script and verify SHA256. | `docs/evidence/DOCKER_BACKUP_RESTORE_20261130.md` | PASS |
| C-13 | A record deleted after backup can be recovered into an isolated database. | Create record, back up, delete record, restore backup, and query restored record. | `docs/evidence/DOCKER_BACKUP_RESTORE_20261130.md` | PASS |
| C-14 | Application image rollback can be performed manually. | Switch image versions and verify services. | `docs/evidence/DOCKER_ROLLBACK_20261129.md` | PASS |
| C-15 | Automatic rollback after an intentionally unhealthy release is demonstrated. | Requires a controlled unhealthy-release test and rollback verification. | No completed evidence available. | BLOCKED |
| C-16 | API and Web images have been published to GHCR with recorded digests. | Inspect successful GitHub Actions release and registry digests. | `docs/evidence/GHCR_RELEASE_20261129.md` | PASS |
| C-17 | CycloneDX SBOM files have been generated for recorded images. | Inspect retained SBOM files. | `docs/evidence/sbom/` | PASS |
| C-18 | SBOM generation and upload are automated in GitHub Actions. | Verify successful CycloneDX generation and artifact upload. | `.github/workflows/docker-ci.yml`; [GitHub Actions Run #7](https://github.com/Alaia1023/TASK-Docker-DevOps/actions/runs/46458415323), commit `ef0a24f`, SBOM artifact uploaded. | PASS |
| C-19 | Vulnerability reports have been generated for recorded images. | Inspect Docker Scout scan results and SARIF evidence. | `docs/evidence/GHCR_RELEASE_20261129.md`, GitHub Actions | PASS |
| C-20 | Vulnerability scanning is performed against the exact published image digest. | Verify successful API and Web digest-based scans in a release run. | `.github/workflows/docker-ci.yml`; [GitHub Actions Run #7](https://github.com/Alaia1023/TASK-Docker-DevOps/actions/runs/46458415323), commit `ef0a24f`. | PASS |
| C-21 | GitHub Actions permissions follow job-level least privilege. | Inspect permissions declared per job. | `.github/workflows/docker-ci.yml` | PASS |
| C-22 | Evidence includes known security and vulnerability limitations. | Inspect vulnerability results and documented limitations. | `FINAL_DOCKER_DELIVERY_PACK.md`, `docs/evidence/GHCR_RELEASE_20261129.md` | PASS |
| C-23 | A threat model and attack-surface assessment is documented. | Review the threat model, architecture, trust boundaries, attack surfaces, threats, controls, and residual risks. | `docs/THREAT_MODEL.md` | PASS |
| C-24 | Runtime health, backup, restore, and rollback procedures are documented. | Inspect operational evidence and scripts. | `docs/evidence/`, `scripts/docker/` | PASS |
| C-25 | API supports graceful shutdown and recovers successfully. | Stop API using configured grace period, inspect exit status and PHP-FPM logs, restart and verify service health. | `compose.yaml`, `docs/evidence/DOCKER_GRACEFUL_SHUTDOWN_20261130.md` | PASS |
## 3. Important Limitations

- Manual image rollback has been tested; automatic rollback after an intentionally unhealthy release has not been demonstrated.
- Backup restoration has been tested in an isolated database, not as an overwrite of the live application database.
- Point-in-time recovery and automatic database failover have not been demonstrated.
- SBOM generation and artifact upload are configured in GitHub Actions, but a successful CI artifact upload is still pending verification.
- Digest-based vulnerability scanning is configured in GitHub Actions, but successful execution against published digests is still pending verification.
- Job-level permissions have been configured and passed actionlint static validation.
- Residual vulnerabilities remain in recorded image scans. The images must not be described as vulnerability-free.
- The recorded runtime build used a working tree containing uncommitted changes. Its Git HEAD alone does not identify every modified source file used in that build.

## 4. Evidence Integrity

Important evidence files and backup artifacts should have SHA256 checksums recorded in the final evidence manifest.

Evidence must not be modified after checksum generation without regenerating the corresponding checksum.

## 5. Status Summary

| Result | Count |
|---|---:|
| PASS | 24 |
| PARTIAL | 0 |
| BLOCKED | 1 |
| Total claims | 25 |

The claims marked PASS have supporting implementation or test evidence.
PARTIAL indicates that only part of the stated requirement has been verified.
BLOCKED identifies requirements that still need implementation or evidence.

This index is intentionally conservative and must be updated when additional
tests or CI improvements are completed.