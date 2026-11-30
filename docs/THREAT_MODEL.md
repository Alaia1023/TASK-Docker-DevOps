# TASK Docker Delivery - Threat Model and Attack Surface Assessment



## 1. Purpose and Scope



This document identifies the main assets, trust boundaries, attack surfaces, threats, existing security controls, and residual risks of the containerized TASK application.



The assessment covers the Docker Compose deployment consisting of:



- Nginx serving the Flutter web application and forwarding application requests.

- A Laravel API running with PHP-FPM.

- A PostgreSQL database.

- Docker Compose networks, volumes, secrets, and container runtime configuration.

- GitHub Actions CI and GitHub Container Registry (GHCR) image delivery.



This is a practical project-level threat assessment. It is not a formal penetration test, independent security audit, or proof that the application is free from vulnerabilities.



## 2. System Architecture



### 2.1 Components



| Component | Responsibility | Network access |

|---|---|---|

| Nginx | Serves the Flutter web application and forwards API requests to PHP-FPM. | Frontend network |

| Laravel API | Handles application logic, authentication, and database operations. | Frontend and backend networks |

| PostgreSQL | Stores application data. | Backend network only |

| Docker Compose | Defines containers, networks, volumes, secrets, and runtime restrictions. | Host-level orchestration |

| GitHub Actions | Runs tests, builds images, generates SBOMs, scans images, and publishes releases. | CI environment and registries |

| GHCR | Stores published container images. | External registry |



### 2.2 Network Topology



The deployment uses two Docker bridge networks:



- `frontend`: connects Nginx and the API.

- `backend`: connects the API and PostgreSQL and is configured as an internal network.



The database is not directly published to a host port.



The web service is bound to `127.0.0.1:8080`, rather than all host interfaces.



The API is connected to both networks because it must receive application requests from Nginx and communicate with PostgreSQL.



### 2.3 Data and Secret Storage



The main persistent data locations are:



- PostgreSQL data stored in the named volume `postgres_data`.

- User-uploaded avatar files stored in the named volume `task_avatars`.

- Application and database credentials supplied through Docker Compose file-backed secrets.



Temporary application runtime data is stored in configured tmpfs mounts.



## 3. Assets to Protect



| Asset | Security objective | Potential impact if compromised |

|---|---|---|

| User accounts and credentials | Confidentiality and integrity | Account takeover and unauthorized access |

| Application database | Confidentiality, integrity, availability | Data disclosure, modification, or loss |

| Uploaded avatar files | Integrity and availability | Malicious uploads or unauthorized modification |

| Application signing key | Confidentiality | Session or application security compromise |

| Database password | Confidentiality | Unauthorized database access |

| Container images | Integrity and provenance | Deployment of malicious or vulnerable software |

| CI credentials and tokens | Confidentiality and least privilege | Unauthorized publishing or repository actions |

| Backup files | Confidentiality and integrity | Exposure or loss of recoverable data |

| Application availability | Availability | Service disruption |



## 4. Trust Boundaries



### Boundary 1: User Browser to Nginx



Users access the web application through the browser.



Nginx is the externally reachable application entry point in the container deployment. Input received through browser requests must be treated as untrusted.



### Boundary 2: Nginx to Laravel API



Nginx forwards application requests to the API over the Docker frontend network.



The API must not assume that data received from the browser is safe merely because it passes through Nginx.



### Boundary 3: Laravel API to PostgreSQL



The API communicates with PostgreSQL over the internal backend network.



Database credentials are provided through a mounted secret file rather than being embedded directly in the image.



### Boundary 4: Host to Container Runtime



The Docker host controls container lifecycle, mounted volumes, secret files, network configuration, and published ports.



A compromised Docker host or Docker administrator can bypass many container-level security controls.



### Boundary 5: Source Repository to CI and Image Registry



GitHub Actions receives source code and executes build and test steps.



The workflow publishes container images to GHCR. CI permissions, third-party actions, dependencies, and registry credentials are therefore part of the software supply-chain trust boundary.



## 5. Threat Actors



The following threat actors are considered:



| Threat actor | Motivation or capability |

|---|---|

| Unauthenticated external user | Exploit exposed application endpoints or submit malicious input |

| Malicious authenticated user | Abuse application functionality or attempt unauthorized data access |

| Compromised application dependency | Introduce malicious code or exploit known vulnerabilities |

| Malicious or compromised CI dependency/action | Modify build outputs or access workflow permissions |

| Attacker with access to the Docker host | Read secrets, alter containers, or access persistent volumes |

| Insider with repository or registry access | Publish unauthorized images or expose sensitive information |



## 6. Attack Surface



The principal attack surfaces are:



1\. HTTP application routes exposed through Nginx.

2\. Laravel API endpoints and authentication mechanisms.

3\. User-supplied request parameters and uploaded files.

4\. Database queries and database credentials.

5\. Docker image layers and installed operating-system packages.

6\. Persistent volumes and backup files.

7\. Docker Compose secrets and host-side secret files.

8\. GitHub Actions workflows, permissions, dependencies, and publishing credentials.

9\. Publicly accessible source code and container image metadata.



The database does not have a published host port in the current Compose configuration.



The API listens on its container network rather than exposing a host port directly.



## 7. Threat Analysis



| ID | Threat | Potential impact | Existing controls | Residual risk |

|---|---|---|---|---|

| T-01 | Unauthorized access to application endpoints | Account or data compromise | Application authentication and Laravel request handling | Application-level authorization still requires dedicated testing |

| T-02 | SQL injection or unsafe database input | Data disclosure or modification | Laravel database access and parameterized query mechanisms | No dedicated penetration test has been performed |

| T-03 | Direct external access to PostgreSQL | Database compromise | Database is only attached to the internal backend network and has no published host port | A compromised API or Docker host may still access the database |

| T-04 | Exposure of application or database secrets | Credential theft and unauthorized access | File-backed Compose secrets; credentials are not intentionally embedded in image layers | Host administrators and processes with access to mounted secret files remain trusted |

| T-05 | Container privilege escalation | Host or container compromise | Non-root API and Nginx users, dropped capabilities, and `no-new-privileges` | Container isolation is not a substitute for host security or kernel hardening |

| T-06 | Unauthorized modification of container filesystem | Persistence of malicious changes | Read-only container root filesystems and restricted tmpfs mounts | Writable volumes and runtime temporary storage remain attack surfaces |

| T-07 | Vulnerable base image or dependency | Remote code execution or service compromise | Multi-stage builds, image scanning, SBOM generation, and package updates | Recorded scans still contain residual vulnerabilities |

| T-08 | Malicious CI workflow or dependency | Unauthorized image publication | Job-level permissions and CI checks | Third-party actions and dependencies remain supply-chain risks |

| T-09 | Unauthorized image replacement | Deployment of malicious application code | GHCR image digests are recorded for a published release | Digest recording alone does not provide image signing or deployment admission enforcement |

| T-10 | Database loss or corruption | Service and data loss | Named PostgreSQL volume and tested logical backup and restore procedure | Point-in-time recovery and automatic failover are not demonstrated |

| T-11 | Resource exhaustion | Application unavailability | CPU and memory limits, Nginx request body size limit | Limits do not prevent all denial-of-service attacks |

| T-12 | Cleartext traffic outside a trusted local environment | Exposure of credentials or application data in transit | Current web port is restricted to localhost | No production TLS termination or public deployment security configuration has been demonstrated |

| T-13 | Malicious file upload | Stored malicious content or resource exhaustion | Application upload handling and restricted storage locations | File type validation, malware scanning, and upload abuse testing require further verification |

| T-14 | Backup disclosure | Exposure of personal or application data | Backup checksum verification and controlled local storage | Backup encryption and off-host access controls have not been demonstrated |



## 8. Existing Security Controls



The following controls have been implemented or verified in the project.



### 8.1 Container Hardening



- API runtime uses a non-root user.

- Nginx uses an unprivileged runtime image.

- API and Nginx use read-only root filesystems.

- `no-new-privileges` is enabled.

- Linux capabilities are dropped for the application containers.

- PostgreSQL receives only the additional capabilities required by its configured runtime.

- Temporary writable directories use bounded tmpfs mounts.



### 8.2 Network Isolation



- PostgreSQL is attached only to the internal backend network.

- Nginx and API communicate through the frontend network.

- API connects to both frontend and backend networks.

- The web port is bound to localhost.

- PostgreSQL is not published to a host port.



### 8.3 Secrets Management



- Application and database credentials are supplied using file-backed Docker Compose secrets.

- Secret values are not intentionally written into Dockerfile instructions.

- Database credentials are read from mounted secret files by the application entrypoint.



### 8.4 Availability and Recovery



- Docker health checks are configured for application services.

- Liveness and readiness endpoints have been tested.

- PostgreSQL data persistence across container recreation has been demonstrated.

- A custom-format PostgreSQL backup has been created and checksum-verified.

- A deleted test record has been recovered into an isolated database.

- Manual application image rollback has been demonstrated.

- API graceful shutdown and recovery have been tested.



### 8.5 Software Supply Chain



- API and Web images use multi-stage builds.

- A CycloneDX SBOM has been generated for recorded images.

- Docker Scout vulnerability reports have been generated.

- GitHub Actions uses job-level permissions.

- Published image digests have been recorded.



CI automation for SBOM artifact upload and digest-based vulnerability scanning still requires successful workflow execution to be fully verified.



## 9. Residual Risks and Limitations



The following risks remain open or only partially addressed:



1\. \*\*TLS:\*\* The current deployment is restricted to localhost. Production deployment over an untrusted network requires TLS termination and secure transport configuration.

2\. \*\*Vulnerability remediation:\*\* Recorded image scans contain residual vulnerabilities. The project must not be described as vulnerability-free.

3\. \*\*Image signing:\*\* Published image digests are recorded, but cryptographic image signing and signature verification are not demonstrated.

4\. \*\*Automatic rollback:\*\* Manual image rollback is tested. Automatic rollback after an intentionally unhealthy release is not demonstrated.

5\. \*\*Database recovery:\*\* Logical backup and isolated restore are tested. Point-in-time recovery and automatic failover are not demonstrated.

6\. \*\*Threat validation:\*\* This document is a project-level assessment, not an independent penetration test or formal security certification.

7\. \*\*Upload security:\*\* Dedicated malicious-file upload and malware-scanning tests have not been demonstrated.

8\. \*\*Monitoring:\*\* Centralized security monitoring, alerting, and intrusion detection are outside the demonstrated project scope.

9\. \*\*Secret rotation:\*\* Automated credential rotation has not been implemented or tested.

10\. \*\*Production deployment:\*\* Public production deployment, TLS configuration, and production-grade operational monitoring have not been demonstrated.



## 10. Recommended Future Improvements



The following improvements are recommended before a public production deployment:



| Priority | Improvement | Reason |

|---|---|---|

| High | Configure TLS and secure reverse-proxy headers | Protect traffic outside localhost |

| High | Remediate remaining high-severity vulnerabilities | Reduce known dependency and base-image risk |

| High | Add automated authorization and security regression tests | Verify access control and application-level security |

| High | Protect and encrypt off-host backups | Reduce backup disclosure and recovery risks |

| Medium | Add image signing and signature verification | Improve software supply-chain integrity |

| Medium | Implement automated secret rotation | Reduce the lifetime of exposed credentials |

| Medium | Add centralized logging, alerting, and security monitoring | Improve incident detection |

| Medium | Test malicious upload handling | Reduce file-upload abuse risk |

| Medium | Implement and test automatic unhealthy-release rollback | Improve release recovery |

| Medium | Perform an independent security assessment | Validate controls beyond configuration inspection |



## 11. Conclusion



The TASK Docker deployment implements several defense-in-depth controls, including network segmentation, non-root application containers, read-only filesystems, restricted capabilities, file-backed secrets, resource limits, health checks, and tested backup and recovery procedures.



These controls reduce the attack surface but do not eliminate application, dependency, host, or supply-chain risks.



The deployment is suitable as a documented and tested course project environment. It must not be represented as a fully security-audited or production-hardened public service without the additional improvements and validation described above.



## 12. Evidence References



- `compose.yaml`

- `backend/Dockerfile`

- `docker/nginx/Dockerfile`

- `docker/nginx/default.conf`

- `.github/workflows/docker-ci.yml`

- `docs/evidence/DOCKER_RUNTIME_HEALTHCHECK_20261130.md`

- `docs/evidence/DOCKER_PERSISTENCE_20261130.md`

- `docs/evidence/DOCKER_BACKUP_RESTORE_20261130.md`

- `docs/evidence/DOCKER_GRACEFUL_SHUTDOWN_20261130.md`

- `docs/evidence/DOCKER_ROLLBACK_20261129.md`

- `docs/evidence/GHCR_RELEASE_20261129.md`

- `docs/evidence/claims-index.md`
