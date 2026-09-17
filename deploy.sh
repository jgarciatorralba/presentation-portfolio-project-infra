#!/usr/bin/env bash

set -Eeuo pipefail

COMPOSE_FILE="docker-compose.yml"

compose() {
    docker compose -f "$COMPOSE_FILE" "$@"
}

echo
echo "========================================"
echo "        Deploying application"
echo "========================================"
echo

echo "[1/6] Pulling images..."
compose pull backend frontend
echo "      ✓ Images pulled"
echo

echo "[2/6] Starting PostgreSQL and backend..."
compose up -d postgres backend
echo "      ✓ PostgreSQL and backend started"
echo

echo "[3/6] Waiting for backend to be ready..."

MAX_ATTEMPTS=30
ATTEMPT=1

until compose exec -T backend php bin/console about >/dev/null 2>&1; do
    if (( ATTEMPT >= MAX_ATTEMPTS )); then
        echo "      ✗ Backend did not become ready"
        exit 1
    fi

    echo "      Backend is not ready yet... ($ATTEMPT/$MAX_ATTEMPTS)"
    sleep 2
    ((ATTEMPT++))
done

echo "      ✓ Backend is ready"
echo

echo "[4/6] Running database migrations..."
compose exec -T backend \
    php bin/console doctrine:migrations:migrate --no-interaction
echo "      ✓ Database migrations completed"
echo

echo "[5/6] Synchronizing projects..."
compose exec -T backend \
    php bin/console app:projects:sync
echo "      ✓ Projects synchronized"
echo

echo "[6/6] Starting frontend and nginx..."
compose up -d frontend nginx
echo "      ✓ Frontend and nginx started"
echo

echo "========================================"
echo "        Deployment completed"
echo "========================================"
echo
