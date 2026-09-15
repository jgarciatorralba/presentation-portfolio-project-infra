#!/usr/bin/env bash

set -Eeuo pipefail

COMPOSE_FILE="docker-compose.yml"

echo "==> Building backend image..."
docker compose -f "$COMPOSE_FILE" build --no-cache backend

echo "==> Starting PostgreSQL and backend..."
docker compose -f "$COMPOSE_FILE" up -d postgres backend

echo "==> Waiting for backend..."
until docker compose -f "$COMPOSE_FILE" exec -T backend php bin/console about >/dev/null 2>&1; do
    echo "    Backend is not ready yet..."
    sleep 2
done

echo "==> Running database migrations..."
docker compose -f "$COMPOSE_FILE" exec -T backend \
    php bin/console doctrine:migrations:migrate --no-interaction

echo "==> Synchronizing projects..."
docker compose -f "$COMPOSE_FILE" exec -T backend \
    php bin/console app:projects:sync

echo "==> Building frontend image..."
docker compose -f "$COMPOSE_FILE" build --no-cache frontend

echo "==> Starting remaining services..."
docker compose -f "$COMPOSE_FILE" up -d frontend nginx

echo "==> Deployment completed."
