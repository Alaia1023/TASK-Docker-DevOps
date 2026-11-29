#!/bin/sh

set -eu

BACKUP_FILE="${1:-}"

if [ -z "$BACKUP_FILE" ]; then
    BACKUP_FILE="$(ls -t backups/*.dump 2>/dev/null | head -n 1 || true)"
fi

if [ -z "$BACKUP_FILE" ] || [ ! -s "$BACKUP_FILE" ]; then
    echo "ERROR: No valid backup file found." >&2
    echo "Usage: ./scripts/docker/restore.sh [backup-file]" >&2
    exit 1
fi

RESTORE_DATABASE="task_restore_test"

echo "===== TASK DATABASE RESTORE TEST ====="
echo "Backup: $BACKUP_FILE"
echo "Target database: $RESTORE_DATABASE"

echo "===== RECREATE TEST DATABASE ====="

docker compose exec -T db sh -c \
    'PGPASSWORD="$(cat /run/secrets/db_password)" psql -v ON_ERROR_STOP=1 -U task -d postgres -c "DROP DATABASE IF EXISTS task_restore_test WITH (FORCE);"'

docker compose exec -T db sh -c \
    'PGPASSWORD="$(cat /run/secrets/db_password)" psql -v ON_ERROR_STOP=1 -U task -d postgres -c "CREATE DATABASE task_restore_test OWNER task;"'

echo "===== RESTORE BACKUP ====="

docker compose exec -T db sh -c \
    'PGPASSWORD="$(cat /run/secrets/db_password)" pg_restore -v -U task -d task_restore_test --no-owner --role=task' \
    < "$BACKUP_FILE"

echo "===== VERIFY RESTORED DATABASE ====="

docker compose exec -T db psql -v ON_ERROR_STOP=1 -U task -d task_restore_test \
    -c "SELECT COUNT(*) AS restored_users FROM users;"

echo "RESTORE TEST COMPLETED"
