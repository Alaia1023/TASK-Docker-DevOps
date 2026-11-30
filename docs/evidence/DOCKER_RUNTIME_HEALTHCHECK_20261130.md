# Docker Runtime Health Check and Recovery Evidence

## 1. Evidence Information

- Project: TASK
- Test date: 2026-11-30
- Environment: Windows Docker Desktop, Git Bash (UCRT64)
- API image: task-api:healthcheck-v1
- Web image: task-web:healthcheck-v1
- Git commit at build time: 9eb62287e25f957aa04850dbcd79d5f5afc9e5dd
- Evidence status: PASS

## 2. Docker Build Validation

Both Docker images were successfully rebuilt.

| Image | Result |
|---|---|
| task-api:healthcheck-v1 | PASS |
| task-web:healthcheck-v1 | PASS |

Both PHP files were checked inside the API image.

| File | Result |
|---|---|
| /var/www/html/routes/web.php | No syntax errors detected |
| /var/www/html/config/version.php | No syntax errors detected |

## 3. Compose Runtime Validation

All three services started successfully.

| Service | Image | Runtime status |
|---|---|---|
| nginx | task-web:healthcheck-v1 | Healthy |
| api | task-api:healthcheck-v1 | Healthy |
| db | postgres:16-alpine | Healthy |

The Nginx service was published only on the localhost interface:

127.0.0.1:8080 -> 8080/tcp

The API and PostgreSQL ports were not published to the host.

## 4. Health Endpoint Tests

Tests were executed through the Nginx entry point.

| Endpoint | HTTP status | Expected | Result |
|---|---:|---:|---|
| /healthz | 200 | 200 | PASS |
| /readyz | 200 | 200 | PASS |
| /version | 200 | 200 | PASS |

The version endpoint returned:

- Application: TASK
- Version: healthcheck-v1
- Git SHA: 9eb62287e25f957aa04850dbcd79d5f5afc9e5dd

## 5. Database Failure Test

PostgreSQL was intentionally stopped using:

docker compose stop db

While PostgreSQL was unavailable, the following results were observed:

| Endpoint | HTTP status | Expected | Result |
|---|---:|---:|---|
| /healthz | 200 | 200 | PASS |
| /readyz | 503 | 503 | PASS |

This confirms that liveness does not depend on database availability, while readiness correctly detects database unavailability.

## 6. Database Recovery Test

PostgreSQL was restarted using:

docker compose start db

After the database recovered, the readiness endpoint returned:

| Endpoint | HTTP status | Expected | Result |
|---|---:|---:|---|
| /readyz | 200 | 200 | PASS |

This confirms successful recovery of application readiness after database restoration.

## 7. Resource Limits

The resolved Docker Compose configuration reported:

| Service | CPU limit | Memory limit |
|---|---:|---:|
| API | 1.0 CPU | 768 MB |
| PostgreSQL | 1.0 CPU | 1024 MB |
| Nginx | 0.5 CPU | 256 MB |

All three services have configured CPU and memory limits.

## 8. Network Exposure

The resolved Compose configuration confirmed:

- Nginx host binding: 127.0.0.1:8080
- API: connected to frontend and backend Docker networks; no host port published
- PostgreSQL: internal backend network only
- Backend network: configured as internal

## 9. Overall Result

PASS: Docker image builds.
PASS: PHP syntax validation.
PASS: Three-service runtime health.
PASS: Liveness endpoint.
PASS: Readiness endpoint.
PASS: Version endpoint and reported Git SHA.
PASS: Liveness during database failure.
PASS: Readiness failure during database outage.
PASS: Readiness recovery after database restart.
PASS: CPU and memory resource limit configuration.
PASS: Localhost-only published port configuration.

## 10. Scope and Limitations

This evidence validates the runtime health endpoints, database failure behavior,
database recovery behavior, and resolved Compose configuration.

It does not prove automatic rollback after an unhealthy release,
database backup integrity, or recovery of deleted production records.

The Git SHA reported by the image identifies the repository HEAD used
for the build. The working tree may also contain uncommitted changes;
the exact source state must be recorded before treating this build as
a fully reproducible release.


## 11. Evidence Capture Metadata

- Evidence metadata capture time (UTC): 2026-11-30T12:55:27Z
- Docker Client version: 29.8.1
- Docker Server version: 29.8.1
- Docker Compose version: v5.5.1
- Git HEAD at evidence capture: 9eb62287e25f957aa04850dbcd79d5f5afc9e5dd
- Git working tree: Modified and untracked files were present.
- Whitespace validation: No whitespace errors reported by git diff --check. Git displayed LF/CRLF conversion warnings for two files.

The image was built using the Git HEAD above, but the working tree contained uncommitted changes. Therefore, the image must not be described as a clean build from a fully committed source tree.

## 12. Network Topology Clarification

- Nginx is connected to the frontend network and publishes host port 8080 only on 127.0.0.1.
- The API is connected to both frontend and backend networks.
- PostgreSQL is connected only to the internal backend network.
- Neither the API nor PostgreSQL publishes a host port.
