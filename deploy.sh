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

info "[1/6] Pulling images..."
compose pull backend frontend
success "Images pulled"
echo

info "[2/6] Starting PostgreSQL and backend..."
compose up -d postgres backend
success "PostgreSQL and backend started"
echo

info "[3/6] Waiting for backend to be ready..."

MAX_ATTEMPTS=30
RETRY_INTERVAL=2
ATTEMPT=1

until compose exec -T backend php bin/console about >/dev/null 2>&1; do
    if (( ATTEMPT >= MAX_ATTEMPTS )); then
        error "Backend did not become ready after $((MAX_ATTEMPTS * RETRY_INTERVAL)) seconds"
        echo
        echo "Backend diagnostic:"
        compose exec -T backend php bin/console about || true
        exit 1
    fi

    echo "      Backend is not ready yet... ($ATTEMPT/$MAX_ATTEMPTS)"

    sleep "$RETRY_INTERVAL"
    ((ATTEMPT++))
done

success "Backend is ready"
echo

info "[4/6] Running database migrations..."
compose exec -T backend \
    php bin/console doctrine:migrations:migrate --no-interaction
success "Database migrations completed"
echo

info "[5/6] Synchronizing projects..."
compose exec -T backend \
    php bin/console app:projects:sync
success "Projects synchronized"
echo

info "[6/6] Starting frontend and nginx..."
compose up -d frontend nginx
success "Frontend and nginx started"
echo

echo "========================================"
echo "        Deployment completed"
echo "========================================"
echo