# TLS Automation for lab067.kasetsart.university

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

### 1. Prerequisites

Ensure you have **Docker** and **Docker Compose** installed on your VM, and that your domain (`lab067.kasetsart.university`) is pointing to your server's IP.

### 2. The Initial "Bootstrapping"

Because Nginx requires certificate files to start in SSL mode, we follow this sequence:

1. **Start Nginx**:

   ```bash
   docker compose up -d nginx
   ```

   _(Note: If Nginx fails to start because certs are missing, you may need to temporarily comment out the port 443 section in `nginx/conf.d/default.conf` and then uncomment it after the next step.)_

2. **Acquire the Certificate**:
   Run this one-time command to get your certs:

   ```bash
   docker compose run --rm certbot certonly \
     --webroot \
     --webroot-path=/var/www/certbot \
     --email YOUR_EMAIL@example.com \
     --agree-tos \
     --no-eff-email \
     -d lab067.kasetsart.university
   ```

3. **Reload Nginx**:
   Now that the certificates exist in `./certbot/conf/live/`, reload Nginx to apply them:
   ```bash
   docker compose up -d
   docker compose exec nginx nginx -s reload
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
0 3 * * * cd /path/to/tls-automation && docker compose run --rm certbot renew && docker compose exec nginx nginx -s reload
```
