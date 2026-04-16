# TLS Automation for lab072.kasetsart.university

## What I Did

I implemented an automated TLS certificate management system using **nginx-proxy** and **acme-companion**. This approach achieves clean separation of concerns — the application container has no knowledge of where certificates come from or how they're managed.

### Architecture

| Container | Role |
|-----------|------|
| **nginx-proxy** | Reverse proxy that auto-discovers containers via Docker socket and routes traffic based on `VIRTUAL_HOST` env var |
| **acme-companion** | Watches running containers, automatically provisions and renews Let's Encrypt certificates for any container with `LETSENCRYPT_HOST` set |
| **app** | Your application — just needs two env vars, zero knowledge of TLS infrastructure |

### Why This is Better Than Hardcoded Certs

The old approach coupled nginx directly to Let's Encrypt paths:

```nginx
# BAD — nginx is coupled to the cert provider
ssl_certificate /etc/letsencrypt/live/lab072.kasetsart.university/fullchain.pem;
ssl_certificate_key /etc/letsencrypt/live/lab072.kasetsart.university/privkey.pem;
```

With nginx-proxy + acme-companion, the app container just declares intent:

```yaml
environment:
  - VIRTUAL_HOST=lab072.kasetsart.university
  - LETSENCRYPT_HOST=lab072.kasetsart.university
```

The infrastructure handles everything else. Swap certbot for another ACME client? The app doesn't change. Switch from Let's Encrypt to another CA? The app doesn't change.

### How It Works

1. **nginx-proxy** reads the Docker socket to discover containers with `VIRTUAL_HOST`
2. It auto-generates nginx config files in `/etc/nginx/conf.d/`
3. **acme-companion** watches for containers with `LETSENCRYPT_HOST`
4. It provisions certs via ACME challenge and stores them in a shared `certs` volume
5. nginx-proxy picks up certs from the shared volume — no hardcoded paths

### Cert Storage

Certificates are stored in a Docker named volume (`certs`), mounted:
- **Read-write** by acme-companion (provisions/renews)
- **Read-only** by nginx-proxy (serves traffic)

This keeps certs out of the repo and decoupled from application code.

---

## How to Use It

### Prerequisites

- Docker and Docker Compose installed on your VM
- Domain (`lab072.kasetsart.university`) pointing to your server's IP
- Ports 80 and 443 open

### Deploy

```bash
docker compose up -d
```

That's it. No manual bootstrapping, no commenting out config blocks, no step-by-step process. The acme-companion will:

1. Wait for nginx-proxy to be ready
2. Detect the `app` container's `LETSENCRYPT_HOST` env var
3. Request a certificate from Let's Encrypt via HTTP-01 challenge
4. Store it in the `certs` volume
5. nginx-proxy automatically picks it up

Check cert status:
```bash
docker compose exec acme-companion ls -la /etc/nginx/certs/
```

### Adding a New App

To add another service behind the same proxy, just add a container with the right env vars:

```yaml
  my-other-app:
    image: my-app:latest
    environment:
      - VIRTUAL_HOST=myapp.lab072.kasetsart.university
      - LETSENCRYPT_HOST=myapp.lab072.kasetsart.university
```

No other config changes needed. The proxy and cert provisioning are fully automatic.

### Renewal

Cert renewal is automatic. acme-companion checks daily and renews certs within 30 days of expiry. Zero manual intervention.

To force a renewal check:
```bash
docker compose exec acme-companion /app/signal_le_service
```

---

## Testing

```bash
# Check HTTPS works
curl -I https://lab072.kasetsart.university

# Check cert details
echo | openssl s_client -connect lab072.kasetsart.university:443 -servername lab072.kasetsart.university 2>/dev/null | openssl x509 -noout -subject -issuer -dates

# SSL Labs test
https://www.ssllabs.com/ssltest/analyze.html?d=lab072.kasetsart.university
```
