# Presentation Portfolio Infrastructure

Docker Compose configuration for deploying the frontend and API behind a single perimeter Nginx.

## Architecture

```text
Internet -> Nginx :80/:443 -> frontend:3000
                           -> backend:9000 (API /api/)

backend:9000 <-> PostgreSQL (private API network)
```

This repository contains the public-facing Nginx and Certbot. The API is maintained in `presentation-portfolio-project-api` and must connect to the external Docker network `portfolio_edge`.

Compose health checks gate startup in dependency order: PostgreSQL, backend, frontend, then Nginx. The deployment script waits for backend health before migrations and for frontend/Nginx health before completing. Nginx compresses eligible responses and caches common static assets for one hour.

## Setup

1. Copy `.env.example` to `.env` and configure the required variables in this, the backend, and the frontend repositories. Set `DOMAIN` to the bare hostname (without a scheme or path). Use the local hostname for integration and the public hostname (for example, `jgarciatorralba.dev`) for production. Both Nginx configs use this value.

2. For production deployments, create the shared Docker network once before deploying. Production declares it as external so containers from the API project can join it. Integration manages its network automatically when run locally:

   ```sh
   docker network create portfolio_edge
   ```

3. Make sure the domain's `A` record points to the VPS and that the firewall only allows SSH, HTTP, and HTTPS traffic. The production Compose override does not publish PostgreSQL's port on the host.

4. Obtain the initial certificate while Nginx is stopped so that Certbot can use port 80:

   ```sh
   DOMAIN="$(sed -n 's/^DOMAIN=//p' .env)"
   EMAIL="$(sed -n 's/^LETSENCRYPT_EMAIL=//p' .env)"
   : "${DOMAIN:?Set DOMAIN in .env to a bare hostname}"
   : "${EMAIL:?Set LETSENCRYPT_EMAIL in .env}"

   docker compose -f docker-compose.yml -f docker-compose.prod.yml \
      --profile certbot run --rm -p 80:80 certbot certonly \
      --standalone \
      --email "$EMAIL" --agree-tos --no-eff-email \
      -d "$DOMAIN" -d "www.$DOMAIN"
   ```

5. Deploy the stack by running the deployment script:

   ```sh
   ./deploy.sh prod
   ```

6. Configure Certbot to use Nginx's shared webroot for future renewals. This avoids stopping Nginx when the certificate is renewed:

   ```sh
   DOMAIN="$(sed -n 's/^DOMAIN=//p' .env)"
   : "${DOMAIN:?Set DOMAIN in .env to a bare hostname}"

   docker compose -f docker-compose.yml -f docker-compose.prod.yml \
      --profile certbot run --rm certbot reconfigure \
      --cert-name "$DOMAIN" --webroot --webroot-path /var/www/certbot
   ```

7. Test renewal configuration:

   ```sh
   docker compose -f docker-compose.yml -f docker-compose.prod.yml \
      --profile certbot run --rm certbot renew --dry-run
   ```

8. Schedule certificate renewal on the VPS host (for example, in `/etc/cron.d/presentation-portfolio-certbot`). Replace the project path with its location on the VPS:

   ```cron
   0 3 * * * root cd /opt/presentation-portfolio-project-infra && { docker compose -f docker-compose.yml -f docker-compose.prod.yml --profile certbot run --rm certbot renew --quiet && docker compose -f docker-compose.yml -f docker-compose.prod.yml exec -T nginx nginx -s reload; } >> /var/log/certbot-renew.log 2>&1
   ```

   Certbot only renews certificates when they are due; the Nginx reload makes a renewed certificate take effect. Keep this scheduler on the host rather than adding cron to the Nginx or Certbot containers.

9. Schedule the Symfony project sync on the VPS host (for example, in `/etc/cron.d/presentation-portfolio-sync`). Replace the project path with its location on the VPS:

   ```cron
   0 0 1,16 * * root cd /opt/presentation-portfolio-project-infra && docker compose -f docker-compose.yml -f docker-compose.prod.yml exec -T backend php bin/console app:projects:sync --env=prod >> /var/log/projects-sync.log 2>> /var/log/projects-sync-error.log
   ```

10. Verify Nginx:

   ```sh
   docker compose -f docker-compose.yml -f docker-compose.prod.yml exec nginx nginx -t
   ```
