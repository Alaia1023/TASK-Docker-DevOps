# Docker Database Backup and Restore Evidence

## Execution Environment

- Date: 2026-11-29
- Environment: Windows Docker Desktop, Git Bash
- Database: PostgreSQL 16 Alpine
- Backup format: PostgreSQL Custom Format (`pg_dump -Fc`)

## Backup Test

Command:

`./scripts/docker/backup.sh`

Result:

- Backup completed successfully.
- Backup file: `backups/task_20261129T165621Z.dump`
- File size: approximately 65 KB.
- Backup file was non-empty.
- Database password was read from the Docker secret.

Status: PASS

## Restore Test

Command:

`./scripts/docker/restore.sh`

Target database: `task_restore_test`

Results:

- Existing test database was dropped and recreated.
- PostgreSQL schema objects were restored.
- Table data was restored.
- Indexes, constraints and foreign keys were restored.
- Verification query returned 1 restored user.
- Script printed `RESTORE TEST COMPLETED`.

Status: PASS

## Safety

The restore script targets only `task_restore_test`.
It does not drop or overwrite the production database `task`.

Backup `.dump` files are excluded from Git. The evidence document and scripts can be committed.

## Reproduction

Run from the repository root with the Docker Compose services running:

1. `./scripts/docker/backup.sh`
2. `./scripts/docker/restore.sh`
