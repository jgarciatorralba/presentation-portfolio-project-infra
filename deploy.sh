#!/usr/bin/env bash

set -Eeuo pipefail

COMPOSE_FILE="docker-compose.yml"

compose() {
    docker compose -f "$COMPOSE_FILE" "$@"
}

echo "==> Pulling images..."
compose pull backend frontend

echo "==> Starting PostgreSQL and backend..."
compose up -d postgres backend

echo "==> Waiting for backend..."

MAX_ATTEMPTS=30
ATTEMPT=1

until compose exec -T backend php bin/console about >/dev/null 2>&1; do
    if (( ATTEMPT >= MAX_ATTEMPTS )); then
        echo "ERROR: Backend did not become ready."
        exit 1
    fi

    echo "    Backend is not ready yet... ($ATTEMPT/$MAX_ATTEMPTS)"
    sleep 2
    ((ATTEMPT++))
done

echo "==> Running database migrations..."
compose exec -T backend \
    php bin/console doctrine:migrations:migrate --no-interaction

echo "==> Synchronizing projects..."
compose exec -T backend \
    php bin/console app:projects:sync

echo "==> Starting frontend and nginx..."
compose up -d frontend nginx

echo "==> Deployment completed."
