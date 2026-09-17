# Presentation Portfolio Infrastructure

Docker Compose configuration for deploying the frontend and API behind a single perimeter Nginx.

## Architecture

```text
Internet -> Nginx :80/:443 -> frontend:3000
                           -> php:9000 (API /api/)

php:9000 <-> PostgreSQL (private API network)
```

This repository contains the public-facing Nginx and Certbot. The API is maintained in `presentation-portfolio-project-api` and must connect to the external Docker network `portfolio_edge`.

## Setup

1. Copy `.env.example` to `.env` and configure the required variables in this, the backend, and the frontend repositories.

2. Create the shared network before starting the API:

   ```sh
   docker network create portfolio_edge
   ```

3. Make sure the domain's `A` record points to the VPS and that the firewall only allows SSH, HTTP, and HTTPS traffic.

4. Obtain the initial certificate while Nginx is stopped so that Certbot can use port 80::

   ```sh
   docker compose down
   docker compose --profile certbot run --rm -p 80:80 certbot certonly \
      --standalone \
      --email admin@example.com --agree-tos --no-eff-email \
    -d "$DOMAIN" -d "www.$DOMAIN"
   ```

5. Deploy the stack by running the deployment script:

   ```sh
   ./deploy.sh <integration|prod>
   ```

6. Verify Nginx:

   ```sh
   docker compose exec nginx nginx -t
   ```
