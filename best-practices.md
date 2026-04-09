# Best Practices for Managing TLS Certificates

These are the practices I follow (and recommend) for managing self-managed TLS certificates on a VM, based on what I learned from setting up this project.

---

## Where to Store the Public and Private Keys

### Keep them out of your repo

Private keys should **never** be committed to Git. In this project, the certificates live in `certbot/conf/`, and that directory should be in `.gitignore`. If someone gets access to your private key, they can impersonate your server.

### Use a dedicated, well-known path

I store certificates under `certbot/conf/`, which maps to `/etc/letsencrypt/` inside the container. This is the default Certbot layout and it keeps things predictable. Avoid scattering certs across random directories.

### Lock down file permissions

On the host machine, private keys should be readable only by root:

```
chmod 600 certbot/conf/live/<domain>/privkey.pem
```

In Docker, I mount the certificate volume as **read-only** (`:ro`) into Nginx so it can read the certs but never modify them. Only the Certbot container has write access.

### Mount the entire `/etc/letsencrypt` directory

Let's Encrypt uses symlinks internally (`live/` → `archive/`). If you only mount `live/`, the symlinks will break. I mount the whole `certbot/conf` directory to avoid this.

---

## How to Manage Renewal

### Automate it

Let's Encrypt certificates expire every 90 days. That's short enough that you _will_ forget if you try to do it manually. Set up a cron job to run renewal automatically:

```
0 3 * * * cd /path/to/tls-automation && docker compose run --rm certbot renew && docker compose exec nginx nginx -s reload
```

Running daily is fine — Certbot only actually renews when the certificate is close to expiring (within 30 days).

### Reload, don't restart

After renewal, Nginx needs to pick up the new certificate. Use `nginx -s reload` instead of restarting the container. A reload is graceful — it doesn't drop active connections.

### Test renewal before you need it

You can do a dry run to make sure the renewal process works without actually requesting a new cert:

```bash
docker compose run --rm certbot renew --dry-run
```

Do this after initial setup so you don't discover a broken renewal process when your cert is about to expire.

### Monitor expiration externally

Don't just trust that your cron job is running. Use an external tool (like SSL Labs, UptimeRobot, or even a simple script) to check your certificate's expiration date from outside your server. If renewal silently fails, you want to know before users start seeing browser warnings.

---

## Other Things I Learned

- **Don't use staging certs in production.** Let's Encrypt has a staging environment for testing. I accidentally used it once and got an untrusted certificate. Make sure you're hitting the production endpoint.
- **Keep a backup of your account key.** The account key (in `certbot/conf/accounts/`) ties your server to your Let's Encrypt account. If you lose it, you can still get new certs, but you might run into rate limits.
- **Rate limits are real.** Let's Encrypt limits you to ~5 duplicate certificates per week. If you're testing, use `--staging` to avoid hitting these limits, then switch to production for the final run.
