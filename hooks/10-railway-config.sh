#!/bin/sh
# Runs on every container start, after install / upgrade, before Apache starts.
# Runs as www-data. Keeps Railway specific settings in sync with the variables.
set -eu
occ() { php /var/www/html/occ "$@"; }

if ! occ status 2>/dev/null | grep -q 'installed: true'; then
    echo "railway-config: Nextcloud is not installed yet, skipping"
    exit 0
fi

# Background jobs are executed by the cron sidecar (see railway-entrypoint.sh)
occ background:cron

# Trusted domains: localhost (index 0) + Railway public domain + health check host + custom domains
i=1
set -f
domains="${NEXTCLOUD_TRUSTED_DOMAINS:-} healthcheck.railway.app"
case " ${NEXTCLOUD_TRUSTED_DOMAINS:-} " in
    *" ${RAILWAY_PUBLIC_DOMAIN:-} "*) ;;
    *) domains="$domains ${RAILWAY_PUBLIC_DOMAIN:-}" ;;
esac
for d in $domains; do
    occ config:system:set trusted_domains "$i" --value="$d"
    i=$((i + 1))
done
set +f

# Reverse proxy (Railway edge): HTTPS only, public host, trusted proxies.
# overwriteprotocol / overwritehost / overwrite.cli.url / trusted_proxies are also
# provided by the image's reverse-proxy.config.php from the OVERWRITE* / TRUSTED_PROXIES variables.
occ config:system:set overwriteprotocol --value=https
if [ -n "${OVERWRITEHOST:-}" ]; then occ config:system:set overwritehost --value="$OVERWRITEHOST"; fi
if [ -n "${OVERWRITECLIURL:-}" ]; then occ config:system:set overwrite.cli.url --value="$OVERWRITECLIURL"; fi
n=0
set -f
for p in ${TRUSTED_PROXIES:-}; do
    occ config:system:set trusted_proxies "$n" --value="$p"
    n=$((n + 1))
done
set +f

# Remove common admin overview warnings
if [ -n "${DEFAULT_PHONE_REGION:-}" ]; then occ config:system:set default_phone_region --value="$DEFAULT_PHONE_REGION"; fi
# Log to stderr so that Nextcloud logs show up in the Railway log view
occ config:system:set log_type --value=errorlog
occ config:system:set loglevel --type=integer --value="${LOG_LEVEL:-2}"
occ config:system:set serverid --type=integer --value="${SERVER_ID:-1}"
occ config:system:set maintenance_window_start --type=integer --value="${MAINTENANCE_WINDOW_START:-1}"

echo "railway-config: done (background mode: cron)"
