# Nextcloud (official image, pinned). Renovate bumps the tag.
# Nextcloud can only be upgraded one major version at a time - see README.
FROM nextcloud:35.0.4-apache

# Railway volumes cannot be shared between services, so the background-job
# runner ("cron") runs as a sidecar process inside this container.
COPY railway-entrypoint.sh /railway-entrypoint.sh
COPY railway-remoteip.conf /etc/apache2/conf-available/railway-remoteip.conf
COPY railway-headers.conf /etc/apache2/conf-available/railway-headers.conf
COPY hooks/railway-maintenance.sh /usr/local/bin/railway-maintenance.sh
COPY hooks/10-railway-config.sh /docker-entrypoint-hooks.d/before-starting/10-railway-config.sh
COPY hooks/20-railway-maintenance.sh /docker-entrypoint-hooks.d/post-installation/20-railway-maintenance.sh
COPY hooks/20-railway-maintenance.sh /docker-entrypoint-hooks.d/post-upgrade/20-railway-maintenance.sh

RUN set -eux; \
    chmod +x /railway-entrypoint.sh /usr/local/bin/railway-maintenance.sh /docker-entrypoint-hooks.d/*/*.sh; \
    # Only one Apache MPM may be loaded (mod_php needs prefork). Blank the other MPM modules instead of
    # deleting the symlinks: Railway's runtime does not apply file deletions of lower image layers here.
    for m in event worker; do : > /etc/apache2/mods-available/mpm_$m.load; : > /etc/apache2/mods-available/mpm_$m.conf; done; \
    a2enmod mpm_prefork; \
    a2enconf railway-remoteip railway-headers; \
    mkdir -p /var/spool/cron/crontabs; \
    echo '*/5 * * * * /usr/local/bin/php -f /var/www/html/cron.php' > /var/spool/cron/crontabs/www-data

ENTRYPOINT ["/railway-entrypoint.sh"]
CMD ["apache2-foreground"]
