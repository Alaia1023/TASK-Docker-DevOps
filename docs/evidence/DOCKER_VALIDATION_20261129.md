# Docker Validation Evidence

## Execution

- Date: 2026-11-29
- Time: 16:34:47 UTC
- Environment: Windows Docker Desktop, Git Bash
- Image tag: v1.0.1
- Command: `./scripts/docker/validate.sh`

## Results

| Check | Result |
|---|---|
| Nginx frontend `/healthz` | PASS (`healthy`) |
| Laravel API `/api/health` | PASS (`status: ok`) |
| API container | PASS (healthy) |
| PostgreSQL container | PASS (healthy) |
| Nginx container | PASS (healthy) |
| Host port exposure | PASS (only port 8080 published) |

## Container Images

- API: `task-api:v1.0.1`
- Frontend: `task-web:v1.0.1`
- Database: `postgres:16-alpine`

## Reproduction

Run `./scripts/docker/validate.sh` from the project root while the Compose services are running.

## Scope

This check verifies frontend and API health endpoints and reports Compose container status. It does not replace the application unit tests, security scans, backup/restore test, or full end-to-end journey tests.
