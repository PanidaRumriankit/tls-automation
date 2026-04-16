#!/bin/bash
# TLS Automation Setup Script
# Usage: ./setup.sh <domain> <email>
# Example: ./setup.sh lab072.kasetsart.university panida.rum@ku.th

set -e

if [ $# -ne 2 ]; then
    echo "Usage: $0 <domain> <email>"
    echo "Example: $0 lab072.kasetsart.university panida.rum@ku.th"
    exit 1
fi

DOMAIN=$1
EMAIL=$2

echo "Setting up TLS automation for $DOMAIN with email $EMAIL"

# Update nginx config with domain
sed -i.bak "s/lab[0-9]*\.kasetsart\.university/$DOMAIN/g" nginx/conf.d/default.conf

# Step 1: Comment out 443 block for initial setup
echo "Step 1: Preparing nginx for initial certificate request..."
sed -i '14,24 s/^/# /' nginx/conf.d/default.conf

# Step 2: Start nginx (HTTP only)
echo "Step 2: Starting nginx on port 80..."
docker compose up -d nginx

# Step 3: Get certificate
echo "Step 3: Requesting certificate from Let's Encrypt..."
docker compose run --rm certbot certonly \
    --webroot \
    --webroot-path=/var/www/certbot \
    --email $EMAIL \
    --agree-tos \
    --no-eff-email \
    -d $DOMAIN

# Step 4: Restore HTTPS config
echo "Step 4: Enabling HTTPS..."
cp nginx/conf.d/default.conf.bak nginx/conf.d/default.conf
docker compose down
docker compose up -d

echo "✅ Setup complete!"
echo "Test your site: https://$DOMAIN"
echo "SSL Labs test: https://www.ssllabs.com/ssltest/analyze.html?d=$DOMAIN"
