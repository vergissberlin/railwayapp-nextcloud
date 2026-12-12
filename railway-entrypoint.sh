#!/bin/sh
# Starts the background-job runner next to Apache, then hands over to the
# official Nextcloud entrypoint (install / upgrade / hooks / apache2-foreground).
set -eu

if [ "$(id -u)" = "0" ] && [ "${NEXTCLOUD_CRON_ENABLED:-true}" = "true" ]; then
    (
        while true; do
            # busybox crond reads /var/spool/cron/crontabs/www-data (runs cron.php every 5 min).
            # cron.php exits quietly until Nextcloud is installed, so it is safe to start early.
            busybox crond -f -L /dev/stdout || true
            echo "railway-entrypoint: crond exited, restarting in 5s"
            sleep 5
        done
    ) &
    echo "railway-entrypoint: cron sidecar started (cron.php every 5 minutes)"
fi

# REDIS_SESSIONS=false keeps PHP sessions on local disk instead of Valkey
if [ "$(id -u)" = "0" ] && [ "${REDIS_SESSIONS:-true}" = "false" ]; then
    printf 'session.save_handler = files\nsession.save_path = "/tmp"\n' > /usr/local/etc/php/conf.d/zz-railway-session.ini
fi

exec /entrypoint.sh "$@"
