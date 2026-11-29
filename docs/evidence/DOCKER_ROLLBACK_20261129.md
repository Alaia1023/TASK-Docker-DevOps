# Docker Rollback and Recovery Evidence

## Execution

- Date: 2026-11-29
- Environment: Windows Docker Desktop, Git Bash
- Previous version: v1.0.1
- Target version: v1.0.2

## Rollback Test

Command:

`IMAGE_TAG=v1.0.1 docker compose up -d`

Results:

- API container switched to `task-api:v1.0.1`.
- Nginx container switched to `task-web:v1.0.1`.
- PostgreSQL remained running and healthy.
- API health endpoint returned HTTP success with `status: ok`.

## Recovery Test

Command:

`IMAGE_TAG=v1.0.2 docker compose up -d`

Results:

- API container switched back to `task-api:v1.0.2`.
- Nginx container switched back to `task-web:v1.0.2`.
- PostgreSQL remained running and healthy.
- Frontend `/healthz` returned `healthy`.
- API `/api/health` returned `status: ok`.
- All three containers reached healthy status.

## Final Status

| Component | Image | Result |
|---|---|---|
| API | task-api:v1.0.2 | PASS |
| Frontend | task-web:v1.0.2 | PASS |
| Database | postgres:16-alpine | PASS |

## Scope and Limitations

This test verifies application image rollback and recovery while retaining the PostgreSQL data volume. It does not test database schema rollback or recovery from a corrupted database.
