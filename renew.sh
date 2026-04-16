#!/bin/bash
# TLS Certificate Renewal Script
# Run this via cron for automatic renewal
# Example: 0 3 * * * /path/to/tls-automation/renew.sh

set -e

cd "$(dirname "$0")"

echo "Starting certificate renewal check..."

# Run renewal
docker compose run --rm certbot renew

# Reload nginx to pick up new certificates
docker compose exec nginx nginx -s reload

echo "✅ Renewal check complete!"
