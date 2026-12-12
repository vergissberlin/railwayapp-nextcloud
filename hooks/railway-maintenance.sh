#!/bin/sh
# One-off repairs after a fresh install or an upgrade (runs as www-data).
set -eu
occ() { php /var/www/html/occ "$@"; }
occ db:add-missing-indices || true
occ db:add-missing-columns || true
occ db:add-missing-primary-keys || true
occ maintenance:repair --include-expensive || true
