# Docker Database Backup and Restore Evidence

## 1. Test Overview

- Project: TASK
- Test date: 2026-11-30
- Test type: PostgreSQL backup and recovery after record deletion
- Result: PASS

## 2. Environment

- Docker Client: 29.8.1
- Docker Server: 29.8.1
- Docker Compose: v5.5.1
- Git HEAD at evidence capture: 9eb62287e25f957aa04850dbcd79d5f5afc9e5dd
- Database image: postgres:16-alpine

## 3. Backup Creation

Command:

    ./scripts/docker/backup.sh

Backup file:

    backups/task_20261130T130242Z.dump

Backup format: PostgreSQL Custom Format (-Fc)
Backup size: approximately 66 KB

SHA256:

    863b4290679da5e6b4a6bce7ac32c5be87513dba41cdea3a5dfe1d5eda880f2f

Checksum verification:

    sha256sum -c

Result: PASS

Output:

    backups/task_20261130T130242Z.dump: OK

## 4. Test Record Creation

A dedicated recovery test table was created in the source database:

    devops_recovery_probe

Test record:

    id = 20261130
    test_marker = TASK_BACKUP_RESTORE_PROOF_20261130

The test record was confirmed present before backup creation.

## 5. Record Deletion

Command:

    DELETE FROM devops_recovery_probe WHERE id = 20261130;

The source database was queried after deletion.

Observed result:

    (0 rows)

Result: PASS - the test record was absent from the source database.

## 6. Restore Procedure

Command:

    ./scripts/docker/restore.sh backups/task_20261130T130242Z.dump

Restore target:

    task_restore_test

The restore script dropped and recreated the isolated test database, then restored the custom-format backup using pg_restore.

The script completed with:

    RESTORE TEST COMPLETED

It also verified that the restored database contained one user record.

Result: PASS

## 7. Recovery Verification

Source database query:

    SELECT * FROM devops_recovery_probe WHERE id = 20261130;

Observed result:

    (0 rows)

Restored database query:

    SELECT * FROM devops_recovery_probe WHERE id = 20261130;

Observed result:

    id       | test_marker
    20261130 | TASK_BACKUP_RESTORE_PROOF_20261130

    (1 row)

Result: PASS - the record deleted after backup was recovered from the backup.

## 8. Recovery Conclusion

The experiment demonstrated the following sequence:

1. Create a test record.
2. Create a PostgreSQL custom-format backup.
3. Delete the test record from the source database.
4. Verify that the source record is absent.
5. Restore the backup into an isolated database.
6. Verify that the deleted record exists in the restored database.

The original application database was not overwritten during restoration.

The original user record was not deleted as part of this experiment.

## 9. Scope and Limitations

- This test demonstrates logical backup and restore using pg_dump and pg_restore.
- Restoration was performed into an isolated database, not over the live application database.
- The experiment does not demonstrate point-in-time recovery or automatic failover.
- The backup file and its SHA256 checksum are retained as evidence.
- The Git working tree contained uncommitted changes during the runtime work; the recorded Git HEAD alone does not identify every modified source file used in that build.

## 10. Post-Test Cleanup

After successful recovery verification:

- Dropped the temporary devops_recovery_probe table from the source database.
- Dropped the isolated task_restore_test database.
- Verified that the temporary table no longer exists.
- Verified that the original users table still contains 1 record.
- Verified that the original backup file remains available.

Cleanup result: PASS

The backup file was retained for audit and evidence purposes.
