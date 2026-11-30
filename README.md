# TASK — Client and Independent Worker Platform

TASK is a platform that connects clients with independent workers.

Clients can publish tasks, while workers can offer their services and submit applications. Once a client selects a worker, a private conversation is opened to coordinate the work. After the task is completed and closed, both participants can leave reviews.

## Features

- Client and worker accounts, user profiles, profile photos, and portfolios.
- Task creation, drafts, search, filters, favorites, and applications.
- Worker selection, private messaging, task completion, and mutual reviews.
- Service marketplace and expressions of interest.
- Cancellations, disputes, reports, and a moderation dashboard.
- Notifications, light and dark themes, and a responsive mobile-friendly interface.

## Project Structure

| Directory | Description |
|---|---|
| `backend/` | Laravel 12 API, authentication, migrations, and tests |
| `mobile/` | Flutter application source for Android, iOS, and Web |
| `docker/` | PHP-FPM and Nginx Docker configurations |
| `scripts/docker/` | Docker validation, database backup, and restore scripts |
| `docs/` | Installation guides, API documentation, architecture, and evidence |
| `.github/workflows/` | GitHub Actions CI and container publishing workflow |
| `compose.yaml` | Docker Compose deployment configuration |

## Docker Deployment

The repository includes a Docker Compose deployment with three services:

- **Nginx:** serves the Flutter Web application and routes API requests.
- **Laravel API:** handles application logic and REST endpoints.
- **PostgreSQL 16:** stores persistent application data.

Only Nginx port `8080` is exposed to the host. The API and database remain on internal Docker networks.

### Prerequisites

- Docker Desktop
- Docker Compose
- Git Bash on Windows, or a compatible shell
- OpenSSL

### Quick Start

Run the following commands from the repository root.

Create local secrets (existing secret files are preserved):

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

Build and start the services:

```bash
docker compose config --quiet
docker compose build
docker compose up -d
```

Run database migrations:

```bash
docker compose exec api sh -c 'export DB_PASSWORD="$(cat "$DB_PASSWORD_FILE")" && php artisan migrate --force'
```

Validate the deployment:

```bash
./scripts/docker/validate.sh
docker compose ps
```

Open the application:

- Frontend: http://localhost:8080
- API health: http://localhost:8080/api/health
- Nginx health: http://localhost:8080/healthz

Keep existing secret files when reusing an initialized PostgreSQL data volume. Do not regenerate the database password without a separate password-rotation procedure.

For the full deployment, security, operations, and recovery instructions, see [FINAL_DOCKER_DELIVERY_PACK.md](FINAL_DOCKER_DELIVERY_PACK.md).

## CI/CD and Container Images

GitHub Actions runs:

1. Laravel backend tests.
2. Flutter static analysis and tests.
3. Docker image builds, vulnerability scans, and GHCR publishing.

Published images use the Git commit SHA as their release tag, allowing each CI release to be identified by its source commit.

Container registry:

- `ghcr.io/alaia1023/task-api`
- `ghcr.io/alaia1023/task-web`

The recorded release digests, CI results, and vulnerability scan findings are documented in [GHCR Release Evidence](docs/evidence/GHCR_RELEASE_20261129.md).

## Operations and Recovery

The repository includes scripts for:

- Deployment health validation: `scripts/docker/validate.sh`
- PostgreSQL backup: `scripts/docker/backup.sh`
- Isolated database restore test: `scripts/docker/restore.sh`

## Verification and Evidence

Verification records are available under `docs/evidence/`:

- [Docker validation](docs/evidence/DOCKER_VALIDATION_20261129.md)
- [Runtime health checks and readiness recovery](docs/evidence/DOCKER_RUNTIME_HEALTHCHECK_20261130.md)
- [PostgreSQL persistence](docs/evidence/DOCKER_PERSISTENCE_20261130.md)
- [Database backup and restore](docs/evidence/DOCKER_BACKUP_RESTORE_20261130.md)
- [Graceful shutdown and API recovery](docs/evidence/DOCKER_GRACEFUL_SHUTDOWN_20261130.md)
- [Image rollback and recovery](docs/evidence/DOCKER_ROLLBACK_20261129.md)
- [GHCR image release](docs/evidence/GHCR_RELEASE_20261129.md)
- [Threat model](docs/THREAT_MODEL.md)
- [Claims and verification status](docs/evidence/claims-index.md)
- [Evidence SHA256 checksums](docs/evidence/SHA256SUMS)

CycloneDX SBOM files are stored in `docs/evidence/sbom/`.

Verify evidence integrity from the repository root:

```bash
sha256sum -c docs/evidence/SHA256SUMS
```

**Verification status:** 24 PASS, 0 PARTIAL, and 1 BLOCKED claims. Refer to the claims index for the exact status and evidence of each claim.

**Security note:** The recorded images still contain known High- and Low-severity vulnerability findings. Automatic rollback after an intentionally unhealthy release has not been demonstrated. See the final delivery pack for the full limitations.

## Source Development Setup

The original source-development workflow is also documented separately:

- [Source installation guide](docs/INSTALLATION_GITHUB.md)
- [Architecture and business rules](docs/ARCHITECTURE.md)
- [API contract](docs/API_CONTRACT.md)
- [Demonstration workflow](docs/DEMONSTRATION.md)
- [Feature coverage](docs/COUVERTURE_FONCTIONNELLE.md)
- [Application validation results](docs/VALIDATION.md)

The source-development setup uses SQLite by default. The Docker deployment uses PostgreSQL.

## Local Demonstration Accounts

The following demo accounts are intended for local development and demonstration.

**Password for all accounts:** `TaskDemo2026!`

| Role | Email |
|---|---|
| Client | `client@task.test` |
| Worker | `worker@task.test` |
| Moderator | `admin@task.test` |

Do not reuse these demonstration credentials in a production environment.

## AI Usage and Individual Contribution

ChatGPT was used as a supporting tool for technical explanations, troubleshooting suggestions, configuration reviews, and documentation preparation.

I independently performed the project implementation and verification work, including Dockerfile and Docker Compose configuration, networking and security controls, CI/CD configuration, container builds, runtime tests, database recovery tests, and evidence preparation.

AI-generated suggestions were reviewed and tested in the project environment. Verification status is based on recorded test results rather than AI-generated claims. The original TASK application source code was used as the project base; my contribution focused on its DevOps and containerization work.

See [AI Usage Disclosure and Individual Contribution](FINAL_DOCKER_DELIVERY_PACK.md#14-ai-usage-disclosure-and-individual-contribution) for details.

## Important Notes

- Real secret files and database backup dumps must never be committed.
- Do not use `docker compose down -v` for normal shutdown because it removes persistent volumes.
- The Docker Compose deployment is a demonstration environment, not a high-availability production cluster.
- Known security findings and deployment limitations are documented in the final delivery pack.
