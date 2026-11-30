# TASK — Final Docker Delivery Pack

- **Project:** TASK — Client and Independent Worker Platform
- **Repository:** https://github.com/Alaia1023/TASK-Docker-DevOps
- **Branch:** `main`
- **Documentation date:** 2026-11-29
- **Deployment:** Docker Compose
- **Container registry:** GitHub Container Registry (GHCR)

---

## 1. Project Overview

TASK is a platform connecting clients with independent workers. It provides task publication, service offers, applications, private messaging, task completion, reviews, and moderation features.

The Docker deployment consists of three services:

- **Nginx:** serves the Flutter Web application and forwards API requests to Laravel.
- **Laravel API:** handles application logic, authentication, and REST endpoints.
- **PostgreSQL:** stores persistent application data.

The original source-development setup supports SQLite. The Docker deployment uses PostgreSQL 16.

## 2. Repository Structure

| Path | Purpose |
|---|---|
| `backend/` | Laravel API, migrations, tests, and application logic |
| `mobile/` | Flutter application source |
| `docker/php/` | PHP-FPM configuration |
| `docker/nginx/` | Nginx configuration and frontend Dockerfile |
| `scripts/docker/` | Backup, restore, validation, and entrypoint scripts |
| `.github/workflows/docker-ci.yml` | GitHub Actions CI and image publishing |
| `compose.yaml` | Three-service Docker Compose deployment |
| `docs/evidence/` | Validation, backup, rollback, and release evidence |
| `docs/evidence/sbom/` | CycloneDX SBOM files |
| `secrets/` | Local Docker secret files; excluded from Git |
| `backups/` | Local database backups; backup files excluded from Git |

## 3. Architecture and Networking

```text
                 Browser
                    |
                    | HTTP :8080
                    v
              Nginx (8080)
              /           \
       Flutter Web       /api/*
                           |
                           v
                    Laravel API
                       :9000
                           |
                           v
                     PostgreSQL
                        :5432
```

Docker networks:

- `frontend`: connects Nginx and Laravel API.
- `backend`: internal network connecting Laravel API and PostgreSQL.

PostgreSQL is not published to a host port. Laravel API port 9000 is also not published. Only Nginx port 8080 is exposed to the host.

The backend network is configured as an internal network.

## 4. Docker Images and OCI Metadata

The API Dockerfile uses multiple build stages:

1. PHP base with required extensions.
2. Composer dependency installation.
3. Production runtime.

The Web Dockerfile uses multiple build stages:

1. Flutter Web build environment.
2. Nginx unprivileged runtime.

Both application images include OCI metadata labels:

- `org.opencontainers.image.version`
- `org.opencontainers.image.revision`

The API runtime and Nginx runtime use non-root users.

The Flutter SDK archive is version-pinned and its SHA-256 checksum is verified during the build.

## 5. Local Installation and Startup

### Prerequisites

- Docker Desktop with Docker Compose.
- Git.
- OpenSSL available in the terminal.

Run all commands from the repository root.

### Create local secrets

Run these commands only for a new deployment:

```bash
mkdir -p secrets
umask 077

if [ ! -f secrets/app_key ]; then
    printf 'base64:%s\n' "$(openssl rand -base64 32 | tr -d '\r\n')" > secrets/app_key
fi

if [ ! -f secrets/db_password ]; then
    openssl rand -hex 32 > secrets/db_password
fi
```

These files are mounted as Docker secrets. Do not commit them or share their contents.

Keep existing secret files when restarting or rebuilding containers. Do not regenerate `db_password` while reusing an initialized PostgreSQL data volume, because the PostgreSQL role password will not automatically change.

Losing or rotating secrets requires a separate recovery procedure.

### Validate and build

```bash
docker compose config --quiet

docker compose build

docker compose up -d
```

### Run database migrations

```bash
docker compose exec api sh -c 'export DB_PASSWORD="$(cat "$DB_PASSWORD_FILE")" && php artisan migrate --force'
```

### Validate the deployment

```bash
./scripts/docker/validate.sh
```

Open the application:

- Frontend: http://localhost:8080
- API health: http://localhost:8080/api/health
- Nginx health: http://localhost:8080/healthz

Check container status:

```bash
docker compose ps
```

All three services should reach healthy status.

## 6. Security Controls

The Compose deployment implements the following controls:

- Docker secrets for the Laravel application key and PostgreSQL password.
- No committed secret files.
- Non-root API and Nginx runtime users.
- Read-only container root filesystems.
- Temporary writable filesystems for required runtime paths.
- Dropped Linux capabilities, with only required PostgreSQL capabilities added back.
- `no-new-privileges` security option.
- Internal backend network.
- No host-published PostgreSQL or PHP-FPM port.
- Application debug mode disabled in production configuration.
- Nginx server tokens disabled.

The database password is read from the mounted secret at container startup.

## 7. CI/CD and GHCR Release

GitHub Actions workflow:

`.github/workflows/docker-ci.yml`

The workflow includes three jobs:

1. Laravel Backend Tests.
2. Flutter Tests, including static analysis.
3. Docker Image Build, vulnerability scanning, and GHCR publishing.

The successful GHCR release was produced by commit:

`e238653158062f4227615f7dd58149b09b954f43`

Both images were published using the commit SHA as the image tag.

### Published API image

`ghcr.io/alaia1023/task-api:e238653158062f4227615f7dd58149b09b954f43`

Digest:

`sha256:a4bf918124c4f1c8f8487f06867a180df00112b995f4661986c0c2c436872438`

### Published Web image

`ghcr.io/alaia1023/task-web:e238653158062f4227615f7dd58149b09b954f43`

Digest:

`sha256:e80833fb62d99deba80246f7967e1150b55dbdb8d3392faa9553e9858fd460bc`

GitHub Actions release evidence:

https://github.com/Alaia1023/TASK-Docker-DevOps/actions/runs/46295637299

The workflow completed successfully. Both image digests were retrieved and recorded.

## 8. SBOM and Vulnerability Scanning

CycloneDX SBOM files are stored under:

`docs/evidence/sbom/`

Available SBOMs:

- `task-api-v1.0.0.cdx.json`
- `task-api-v1.0.2.cdx.json`
- `task-web-v1.0.0.cdx.json`
- `task-web-v1.0.2.cdx.json`

SBOM generation uses Docker Scout.

### Latest recorded image scan results

| Image | Critical | High | Medium | Low |
|---|---:|---:|---:|---:|
| API | 0 | 2 | 0 | 1 |
| Web | 0 | 1 | 0 | 1 |

The images are not vulnerability-free. Remaining findings include a High-severity musl issue and a Low-severity libxml2 issue. The available Alpine package repository did not provide the required musl fix during validation.

The older Web image had substantially more reported vulnerabilities. The updated Web image reduced the findings to the two listed above.

These results represent the recorded scan state at release time and should be refreshed when rebuilding or updating base images.

## 9. Database Backup and Restore

Database backups use PostgreSQL custom format (`pg_dump -Fc`).

Create a backup:

```bash
./scripts/docker/backup.sh
```

Restore into the isolated test database:

```bash
./scripts/docker/restore.sh
```

The restore script targets `task_restore_test`, not the application database `task`.

The recorded restore test confirmed restored schema and data, including a successful query returning one restored user.

Backup files are stored locally under `backups/` and are excluded from Git.

Do not run restore commands against the production database without a separately reviewed recovery procedure.

## 10. Rollback and Recovery

The deployment supports selecting application image versions through `IMAGE_TAG`.

Example rollback:

```bash
IMAGE_TAG=v1.0.1 docker compose up -d
```

Return to the newer version:

```bash
IMAGE_TAG=v1.0.2 docker compose up -d
```

The recorded test confirmed:

- API image switching.
- Web image switching.
- PostgreSQL remaining healthy.
- Frontend health endpoint responding.
- API health endpoint returning `status: ok`.
- All three services returning to healthy status.

This test verifies application image rollback while retaining the PostgreSQL data volume.

It does not demonstrate database schema rollback or recovery from a corrupted database.

## 11. Operational Commands

View service status:

```bash
docker compose ps
```

View recent logs:

```bash
docker compose logs --tail=50
```

Follow logs:

```bash
docker compose logs -f
```

Stop services gracefully:

```bash
docker compose stop
```

Start services:

```bash
docker compose start
```

Recreate services:

```bash
docker compose up -d
```

Do not use `docker compose down -v` for normal shutdown: removing volumes can permanently delete persistent database data.

## 12. Evidence Index

| Evidence | Location |
|---|---|
| Docker validation | `docs/evidence/DOCKER_VALIDATION_20261129.md` |
| Runtime health checks and readiness recovery | `docs/evidence/DOCKER_RUNTIME_HEALTHCHECK_20261130.md` |
| PostgreSQL persistence across container recreation | `docs/evidence/DOCKER_PERSISTENCE_20261130.md` |
| PostgreSQL backup and isolated restore | `docs/evidence/DOCKER_BACKUP_RESTORE_20261130.md` |
| Graceful shutdown and API recovery | `docs/evidence/DOCKER_GRACEFUL_SHUTDOWN_20261130.md` |
| Application image rollback | `docs/evidence/DOCKER_ROLLBACK_20261129.md` |
| GHCR release and image digests | `docs/evidence/GHCR_RELEASE_20261129.md` |
| CycloneDX SBOM files | `docs/evidence/sbom/` |
| Threat model and attack surface assessment | `docs/THREAT_MODEL.md` |
| Claims and verification status | `docs/evidence/claims-index.md` |
| Evidence integrity checksums | `docs/evidence/SHA256SUMS` |

All evidence checksums can be verified from the repository root with:

```bash
sha256sum -c docs/evidence/SHA256SUMS
```
## 13. Known Limitations

- Remaining High- and Low-severity image vulnerabilities are documented and require future base-image or package updates. The images must not be described as vulnerability-free.
- The recorded rollback test covers manual application image switching and retained database data. Automatic rollback after an intentionally unhealthy release has not been demonstrated.
- Database backup and isolated restore have been tested. Point-in-time recovery, automatic failover, and recovery from physical database corruption have not been demonstrated.
- CI workflow configuration includes CycloneDX SBOM generation and artifact upload, but successful execution and artifact availability must be verified in a remote GitHub Actions run.
- Digest-based vulnerability scanning is configured in the workflow but remains pending successful remote execution verification.
- The deployment is a Docker Compose demonstration environment, not a production high-availability cluster.
- TLS termination, production domain configuration, centralized monitoring, automated secret rotation, and production backup retention are outside the demonstrated scope.
- The threat model is a project-level assessment, not an independent penetration test or formal security certification.
- GitHub Actions may report Node.js runtime deprecation warnings for third-party actions. These warnings must be reviewed when updating workflow dependencies.

## 14. AI Usage Disclosure and Individual Contribution

### AI Usage Disclosure

Generative AI tools, including ChatGPT, were used as supporting tools during this project.

AI assistance was used for:
- Explaining Docker, Docker Compose, container security, networking, and CI/CD concepts.
- Suggesting implementation approaches and troubleshooting steps.
- Reviewing configuration files and helping interpret command output and test results.
- Supporting the preparation and organization of technical documentation and evidence.

AI-generated suggestions and commands were reviewed, adapted where necessary, and tested in the project environment. AI assistance was not treated as proof that a feature worked. Verification claims in this delivery pack are based on recorded command output, test results, or CI execution evidence.

### Individual Contribution

I independently carried out the DevOps and containerization work for the TASK application. The original TASK application source code was used as the project base; my contribution focused on its containerization, deployment configuration, operational validation, and delivery evidence.

My work included:

- Creating and maintaining the multi-stage Dockerfiles for the Laravel API and Flutter web frontend.
- Configuring the three-service Docker Compose deployment with PostgreSQL, Nginx, and the API.
- Implementing service networking, persistent volumes, localhost-only port exposure, health checks, and resource limits.
- Applying container security controls, including non-root execution, read-only filesystems, dropped capabilities, and Docker secrets.
- Implementing and testing application health, readiness, and version endpoints.
- Configuring GitHub Actions for backend and frontend tests, image builds, vulnerability scanning, and GHCR publishing.
- Preparing CycloneDX SBOM files and reviewing vulnerability scan results.
- Executing and documenting runtime validation, database persistence, backup and restore, graceful shutdown, and manual image rollback tests.
- Preparing the threat model, claims index, checksum manifest, and final delivery documentation.

I was responsible for running the commands, inspecting the results, correcting configuration issues, and recording the evidence. Any functionality that has not been successfully demonstrated is explicitly identified as PARTIAL or BLOCKED in the claims index.

## 15. Final Repository State

The final documentation and evidence should be committed to the `main` branch.

The repository should not contain:

- Real `.env` files.
- Secret values.
- PostgreSQL dump files.
- Local runtime credentials.

The final Git working tree should be clean after committing the delivery documentation.
---

**End of Final Docker Delivery Pack**