\# Docker PostgreSQL Persistence Evidence



\## 1. Objective



Verify that PostgreSQL data survives database container recreation through a persistent Docker named volume.



\## 2. Environment



\- Capture time (UTC): 2026-11-30T13:47:20Z

\- Docker Client/Server: 29.8.1

\- Docker Compose: v5.5.1

\- Git commit: 9eb62287e25f957aa04850dbcd79d5f5afc9e5dd

\- Database image: postgres:16-alpine

\- Database service: db



\## 3. Persistent Volume



Mount destination:



`/var/lib/postgresql/data`



Named volume before recreation:



`task-docker-devops\_postgres\_data`



Named volume after recreation:



`task-docker-devops\_postgres\_data`



The volume name and mount destination remained unchanged.



\## 4. Container Recreation



Original database container ID:



`4e01a94c166f7dd0a215e1a0dff3bf879b9304dd2dfe94e545ae40a996de087a`



New database container ID:



`f4c335bcd44bd36411efbeb96c12e276c0a41410e61fddcbcae0f8d8ea78026e`



The database container was recreated using:



`docker compose up -d --no-deps --force-recreate db`



The API and Nginx containers were not recreated.



\## 5. Data Persistence Test



A dedicated test record was inserted before recreation.



\- Table: `devops\_persistence\_probe`

\- Record ID: `20261130`

\- Marker: `TASK\_CONTAINER\_RECREATION\_PROOF\_20261130`



Query executed after recreation:



`SELECT \* FROM devops\_persistence\_probe WHERE id = 20261130;`



Result: 1 row returned successfully.



The original marker and timestamp were preserved:



`2026-11-30 13:43:04.544067+00`



\## 6. Runtime Status After Recreation



\- PostgreSQL: healthy

\- Laravel API: healthy

\- Nginx: healthy

\- PostgreSQL data query: successful



\## 7. Result



\*\*PASS\*\*



The PostgreSQL container ID changed after forced recreation. The named volume remained identical. The test record inserted before recreation remained readable afterward.



This demonstrates PostgreSQL data persistence across database container recreation.



\## 8. Scope and Limitations



This test proves persistence across container recreation while the named volume is retained.



It does not prove:



\- Data recovery after deleting the named volume.

\- Point-in-time recovery.

\- Database replication or failover.

\- Automatic rollback after a failed release.



A separate backup and restore test is documented in `DOCKER\_BACKUP\_RESTORE\_20261130.md`.



## 9. Evidence Integrity



The SHA256 checksum of this evidence file is generated separately after the file is finalized.
