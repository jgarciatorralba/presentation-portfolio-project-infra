#!/usr/bin/env bash

set -Eeuo pipefail

ENVIRONMENT="${1:-}"

if [[ -z "$ENVIRONMENT" ]]; then
    echo "Usage: $0 <integration|prod>" >&2
    exit 1
fi

case "$ENVIRONMENT" in
    integration)
        COMPOSE_OVERRIDE_FILE="docker-compose.integration.yml"
        ;;
    prod)
        COMPOSE_OVERRIDE_FILE="docker-compose.prod.yml"
        ;;
    *)
        echo "ERROR: Unsupported environment '$ENVIRONMENT'." >&2
        echo "Supported environments: integration, prod" >&2
        exit 1
        ;;
esac

COMPOSE_BASE_FILE="docker-compose.yml"

compose() {
    docker compose \
        -f "$COMPOSE_BASE_FILE" \
        -f "$COMPOSE_OVERRIDE_FILE" \
        "$@"
}

info() {
    echo "==> $*"
}

success() {
    echo "      ✓ $*"
}

error() {
    echo "      ✗ $*" >&2
}

echo
echo "========================================"
echo "        Deploying application"
echo "========================================"
echo
echo "Environment: $ENVIRONMENT"
echo

info "[1/5] Pulling images..."
compose pull backend frontend
success "Images pulled"
echo

info "[2/5] Starting PostgreSQL and backend, waiting for health checks..."
compose up -d --wait --wait-timeout 180 postgres backend
success "PostgreSQL and backend are healthy"
echo

info "[3/5] Running database migrations..."
compose exec -T backend \
    php bin/console doctrine:migrations:migrate --no-interaction
success "Database migrations completed"
echo

info "[4/5] Synchronizing projects..."
compose exec -T backend \
    php bin/console app:projects:sync
success "Projects synchronized"
echo

info "[5/5] Starting frontend and nginx, waiting for health checks..."
compose up -d --wait --wait-timeout 180 frontend nginx
success "Frontend and nginx are healthy"
echo

echo "========================================"
echo "        Deployment completed"
echo "========================================"
echo