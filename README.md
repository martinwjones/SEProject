# Awesome Job Board

Personal learning project to build a lean, fast Job Board to better understand the platform engineering, configuration and architecture of API Manager, Choreo, OpenChoreo and associated technologies to implement this.

Please see the /docs directory for details.

## Deliverables

| Milestone | Documents | Artefacts |
| --- | --- | --- |
| **1: Architecture** | [requirements.md](docs/requirements.md) (incl. expanded use cases), [architecture.md](docs/architecture.md), [deployment.md](docs/deployment.md) | — |
| **2: Design** | [api-design.md](docs/api-design.md), [database-design.md](docs/database-design.md), [ux-design.md](docs/ux-design.md) | OpenAPI specs in [apis/](apis/), Flyway migrations in [db/](db/), [interactive UX prototype](https://claude.ai/artifact/1fL569QE5X5xbz3uftK62f) (source in [docs/ux/canvas/](docs/ux/canvas/)) |

## Getting started (VS Code Dev Containers)

Everything runs in containers. The only things you need on your machine are **Docker** (Docker Desktop or Rancher Desktop, with at least 8 GB memory allocated) and **VS Code** with the Dev Containers extension.

1. `cp .env.example .env`
2. In VS Code: **Dev Containers: Reopen in Container**. The default `app` profile starts PostgreSQL + pgvector, RabbitMQ, MinIO and Mailpit, then runs the migrations and loads the dev seed data.
3. Inside the container:
   * `make psql` opens a database shell
   * `make migrate` / `make seed` re-applies the schema and seed data
   * `make lint-api` lints the OpenAPI specs (Spectral)

WSO2 Identity Server, API Manager, OpenLDAP and a mock OIDC provider are already defined in `.devcontainer/docker-compose.yml`, but commented out. They are switched on in Milestone 3 (see [deployment.md §1.2](docs/deployment.md)).
