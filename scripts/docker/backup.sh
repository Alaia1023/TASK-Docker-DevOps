#!/bin/sh

set -eu

BACKUP_DIR="backups"
TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
BACKUP_FILE="${BACKUP_DIR}/task_${TIMESTAMP}.dump"

mkdir -p "$BACKUP_DIR"

echo "===== TASK DATABASE BACKUP ====="
echo "Output: $BACKUP_FILE"

if ! docker compose exec -T db sh -c \
    'PGPASSWORD="$(cat /run/secrets/db_password)" pg_dump -U task -d task -Fc' \
    > "$BACKUP_FILE"; then
    rm -f "$BACKUP_FILE"
    echo "ERROR: Database backup failed." >&2
    exit 1
fi

if [ ! -s "$BACKUP_FILE" ]; then
    rm -f "$BACKUP_FILE"
    echo "ERROR: Backup file is empty." >&2
    exit 1
fi

echo "BACKUP SUCCESSFUL"
ls -lh "$BACKUP_FILE"
