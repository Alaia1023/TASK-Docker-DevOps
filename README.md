# TASK

TASK is a platform that connects clients with independent workers.

Clients can publish tasks, while workers can offer their services and submit applications. Once a client selects a worker, a private conversation is opened to coordinate the work. After the task is completed and closed, both participants can leave reviews.

## Features

- Client and worker accounts, user profiles, profile photos, and portfolios.
- Task creation, drafts, search, filters, favorites, and applications.
- Worker selection, private messaging, task completion, and mutual reviews.
- Service marketplace and expressions of interest.
- Cancellations, disputes, reports, and a moderation dashboard.
- Notifications, light and dark themes, and a responsive mobile-friendly interface.

## Project Structure

| Directory | Description |
|---|---|
| `backend/` | Laravel 12 API, Sanctum authentication, SQLite migrations, and tests |
| `mobile/` | Flutter source code for Android, iOS, and web |
| `docs/` | Installation guides, API documentation, architecture, and validation reports |
| `web/` | Compiled web application, included in the Windows distribution package |
| `tools/php/` | Portable PHP runtime, included in the Windows distribution package |

## Getting Started

**From GitHub:**

Follow the instructions in [INSTALLATION_GITHUB.md](docs/INSTALLATION_GITHUB.md).

Installed dependencies, `.env` files, local databases, the portable PHP runtime, and compiled web assets are not included in the Git repository.

**From the complete Windows distribution package:**

1. Extract the package.
2. Run `LANCER_TASK.cmd`.
3. The launcher initializes the database if necessary and starts the application.

Open the application at:

`http://127.0.0.1:3000`

The API runs on port `8000`.

To stop the application servers, run `ARRETER_TASK.cmd`.

Existing databases are preserved when restarting the application.

### Demo Accounts

The following demo accounts are available for local testing.

**Password for all accounts:** `TaskDemo2026!`

| Role | Email |
|---|---|
| Client | `client@task.test` |
| Worker | `worker@task.test` |
| Moderator | `admin@task.test` |

These demo accounts and development HTTP servers are intended for local use only.

## Documentation

- [Installation Guide and Test Commands](docs/INSTALLATION_GITHUB.md)
- [Architecture and Business Rules](docs/ARCHITECTURE.md)
- [API Contract](docs/API_CONTRACT.md)
- [Demonstration Workflow](docs/DEMONSTRATION.md)
- [Feature Coverage](docs/COUVERTURE_FONCTIONNELLE.md)
- [Validation Results and Limitations](docs/VALIDATION.md)
