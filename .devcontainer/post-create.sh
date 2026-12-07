#!/usr/bin/env bash
# First-run bootstrap for the Dev Container `app` profile (deployment.md §1.2).
# Milestone 2 scope: wait for Postgres, run Flyway migrations, load dev seed data,
# create the MinIO buckets. IAM + API bootstrap is added in Milestone 3.
set -euo pipefail
cd "$(dirname "$0")/.."

[ -f .env ] || cp .env.example .env

echo "⏳ Waiting for PostgreSQL at ${PGHOST:-postgres}..."
for _ in $(seq 1 60); do
  pg_isready -q && break
  sleep 1
done

make migrate
make seed

echo "🪣 Creating MinIO buckets (cvs, logos)..."
docker run --rm --network ajb_default --entrypoint sh minio/mc:RELEASE.2024-11-21T17-21-54Z -c "
  mc alias set local http://minio:9000 \"${MINIO_ROOT_USER:-ajb-minio}\" \"${MINIO_ROOT_PASSWORD:-ajb-minio-secret}\" >/dev/null &&
  mc mb --ignore-existing local/cvs local/logos >/dev/null" \
  || echo "⚠️  Skipped bucket creation (docker-outside-of-docker not available yet). Re-run: make buckets"

cat <<'EOF'

✅ Awesome Job Board dev environment is ready.

  PostgreSQL      postgres:5432 / localhost:5432   (make psql)
  RabbitMQ        http://localhost:15672           (ajb / ajb)
  MinIO console   http://localhost:9001            (see .env)
  Mailpit         http://localhost:8025            (captured email)

  Seed personas:  Dilnoza Perera (seeker) · Nadeeka Wijesinghe (Northbridge partner admin, LDAP)
                  James Carter (Northbridge recruiter) · Priya Raman (Lumen partner admin, OIDC)
                  Jennifer Fernando (platform admin)
  Login for these personas arrives with WSO2 IS in Milestone 3.
EOF
