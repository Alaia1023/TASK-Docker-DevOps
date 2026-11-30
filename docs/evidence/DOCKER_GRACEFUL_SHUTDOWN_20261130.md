# Docker Graceful Shutdown and Recovery Evidence



## 1. Test Information



| Field | Value |
|---|---|
| Test date | 2026-11-30 |
| Evidence capture time (UTC) | 2026-11-30T14:12:14Z |
| Environment | Windows Docker Desktop, Git Bash |
| Docker Client | 29.8.1 |
| Docker Server | 29.8.1 |
| Docker Compose | v5.5.1 |
| Git HEAD at capture time | `9eb62287e25f957aa04850dbcd79d5f5afc9e5dd` |
| API image | `task-api:healthcheck-v1` |
| API container | `task-docker-devops-api-1` |



**Source state limitation:** The working tree contained modified and untracked files during this test. The Git HEAD identifies the committed baseline, but does not independently identify every source and configuration change used by the running containers.



## 2. Configuration



The API service in `compose.yaml` defines:



```yaml

stop_grace_period: 30s

```



The API container runs PHP-FPM in the foreground. Its entrypoint uses `exec` to replace the shell process with the application process, allowing Docker stop signals to reach PHP-FPM.



## 3. Test Procedure



The API was stopped using the Compose configuration, without overriding the timeout:



```bash

docker compose stop api

```



The container state was inspected:



```bash

docker inspect "$(docker compose ps -a -q api)" --format 'Status={{.State.Status}} ExitCode={{.State.ExitCode}} OOMKilled={{.State.OOMKilled}} Error={{.State.Error}} FinishedAt={{.State.FinishedAt}}'

```



Observed result:



```text

Status=exited

ExitCode=0

OOMKilled=false

Error=

FinishedAt=2026-11-30T14:08:35.166435856Z

```



## 4. PHP-FPM Shutdown Evidence



The API container logs were inspected:



```bash

docker compose logs --tail 50 api

```



Relevant output:



```text

[30-Nov-2026 14:08:35] NOTICE: Finishing ...

[30-Nov-2026 14:08:35] NOTICE: exiting, bye-bye!

```



This confirms that PHP-FPM completed its shutdown sequence and exited normally.



## 5. Recovery Test



The API was restarted:



```bash

docker compose up -d api

```



The services were checked:



```bash

docker compose ps

```



Final observed status:



| Service | Container | Final status |
|---|---|---|
| API | task-docker-devops-api-1 | Up, healthy |
| PostgreSQL | task-docker-devops-db-1 | Up, healthy |
| Nginx | task-docker-devops-nginx-1 | Up, healthy |



The API initially reported `health: starting` immediately after restart. A subsequent health check confirmed that all three services had recovered to `healthy`.



## 6. Result



**PASS**



The API container:

- Used a configured 30-second stop grace period.

- Exited with exit code 0.

- Was not OOM-killed.

- Reported no container-level error.

- Produced PHP-FPM shutdown messages confirming normal termination.

- Restarted successfully.

- Returned to healthy status, with PostgreSQL and Nginx also healthy.



## 7. Scope and Limitations



This test demonstrates graceful shutdown and service recovery for the API container.



It does not demonstrate:

- Recovery from a corrupted database.

- Automatic rollback after an unhealthy release.

- Zero-downtime deployment.

- Graceful shutdown behavior under sustained production traffic.

- Full application-level request draining under load.



The Nginx health check currently uses the application `/healthz` endpoint through the API. Therefore, API unavailability can temporarily affect Nginx health reporting even when the Nginx process itself is running. This behavior should be considered when interpreting health status during API shutdown.



## 8. Evidence Integrity



The evidence records the Git HEAD and working-tree limitation at capture time. The test results are based on the actual Docker inspection output, container logs, and final Compose service status.



No claim is made that the tested source tree was fully committed or reproducible from the recorded Git commit alone.
