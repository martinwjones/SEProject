# Awesome Job Board — developer tasks.
# Targets marked (host) run from your Mac terminal (need only Docker);
# everything else runs inside the Dev Container.

COMPOSE   := docker compose -f .devcontainer/docker-compose.yml
DB_URL    = jdbc:postgresql://$${PGHOST:-postgres}:$${PGPORT:-5432}/$${PGDATABASE:-jobboard}
SPECTRAL  = docker run --rm -v "$$PWD":/work -w /work stoplight/spectral:6.14.2

.PHONY: help up down reset migrate seed psql lint-api buckets

help:            ## List targets
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

up:              ## (host) Start the infrastructure services
	$(COMPOSE) up -d postgres rabbitmq minio mailpit

down:            ## (host) Stop all services (keeps data)
	$(COMPOSE) down

reset:           ## (host) Stop all services and DELETE local data volumes
	$(COMPOSE) down -v

migrate:         ## Apply Flyway migrations in db/migrations
	flyway -url="$(DB_URL)" -user="$${PGUSER:-postgres}" -password="$${PGPASSWORD:-postgres}" \
	  -locations=filesystem:db/migrations migrate

seed:            ## Load synthetic dev data (idempotent; wipes application data)
	psql -v ON_ERROR_STOP=1 -q -f db/seed/dev_seed.sql

psql:            ## Open psql against the dev database
	psql

lint-api:        ## Lint OpenAPI definitions in apis/ with Spectral (Docker)
	$(SPECTRAL) lint "apis/*.yaml"

buckets:         ## Create MinIO buckets (cvs, logos)
	docker run --rm --network ajb_default --entrypoint sh minio/mc:RELEASE.2024-11-21T17-21-54Z -c \
	  'mc alias set local http://minio:9000 $${MINIO_ROOT_USER:-ajb-minio} $${MINIO_ROOT_PASSWORD:-ajb-minio-secret} >/dev/null && mc mb --ignore-existing local/cvs local/logos'
