# TASK Database Backups

This directory stores local PostgreSQL backups created during Docker operations and recovery tests.

Backup files use PostgreSQL custom format (pg_dump -Fc).

The .dump files are intentionally excluded from Git because they contain application data.

The restore test uses a separate database named task_restore_test and does not overwrite the task database.
