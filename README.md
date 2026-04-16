# TLS Automation for lab072.kasetsart.university

## What I Did

I implemented a dual-container architecture using **Docker Compose** to handle web serving and certificate management independently.

### 1. Orchestrated Dependency

The system uses two services:

- **Nginx**: An instance serves as the gateway. It handles the `/.well-known/acme-challenge/` requests for domain validation and serves the final HTTPS content.
- **Certbot**: A container that specialized in interacting with Let's Encrypt APIs to request and renew certificates.

### 2. Shared Volume Strategy

The connection between these services is handled via two shared volumes:

- `certbot/www`: A shared webroot where Certbot places temporary challenge files and Nginx serves them to the public internet.
- `certbot/conf`: The vault where certificates are stored. Nginx mounts this with read-only permissions to consume the `.pem` files without being able to modify them.

### 3. Pre-configured Nginx

I've already prepared the `default.conf` to handle both:

- **Port 80**: Redirects all traffic to HTTPS, except for ACME challenge requests.
- **Port 443**: Terminates SSL using the paths provided by Let's Encrypt.

---

## How to Use It

### Quick Setup

For a new VM, use the setup script:
```bash
./setup.sh lab072.kasetsart.university panida.rum@ku.th
```

### Manual Setup

### 1. Prerequisites

Ensure you have **Docker** and **Docker Compose** installed on your VM, and that your domain (`lab072.kasetsart.university`) is pointing to your server's IP.

### 2. The Initial "Bootstrapping"

Nginx won't start if it can't find the certificate files referenced in the 443 block. But we need Nginx running on port 80 for Certbot to verify domain ownership. So the first-time setup goes like this:

1. **Comment out the port 443 block** in `nginx/conf.d/default.conf` so Nginx can start with only port 80.

2. **Start Nginx (HTTP only)**:

   ```bash
   docker compose up -d nginx
   ```

3. **Acquire the Certificate**:
   Run this one-time command to get your certs:

   ```bash
   docker compose run --rm certbot certonly \
     --webroot \
     --webroot-path=/var/www/certbot \
     --email panida.rum@ku.th \
     --agree-tos \
     --no-eff-email \
     -d lab072.kasetsart.university
   ```

4. **Uncomment the port 443 block** in `nginx/conf.d/default.conf` now that the cert files exist.

5. **Restart Nginx** to apply the HTTPS config:
   ```bash
   docker compose down
   docker compose up -d
   ```

### 3. Renewing Certificates

Renewal is simple and zero-downtime:

```bash
# Run renewal
docker compose run --rm certbot renew

# Apply new certs to Nginx
docker compose exec nginx nginx -s reload
```

### 4. Automation (Optional)

You can automate this by adding a cron job (`crontab -e`):

```cron
0 3 * * * cd /path/to/tls-automation && ./renew.sh
```

Or manually:
```cron
0 3 * * * cd /path/to/tls-automation && docker compose run --rm certbot renew && docker compose exec nginx nginx -s reload
```

## Modern SSL Configuration

The nginx configuration now includes:

1. **TLS 1.2 and 1.3 only** - No older, insecure protocols
2. **Strong cipher suites** - Modern ciphers with forward secrecy
3. **HSTS** - Strict-Transport-Security header with 2-year max-age
4. **OCSP stapling** - For faster certificate validation (when supported)
5. **HTTP → HTTPS redirect** - All HTTP traffic is redirected to HTTPS

## Testing

Test your SSL configuration with:
```bash
# Test with SSL Labs
https://www.ssllabs.com/ssltest/analyze.html?d=lab072.kasetsart.university

# Test with openssl
echo | openssl s_client -connect lab072.kasetsart.university:443 -servername lab072.kasetsart.university
```
