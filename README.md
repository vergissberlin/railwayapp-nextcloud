# Nextcloud for railway.app

![Template Header](https://raw.githubusercontent.com/vergissberlin/railwayapp-nextcloud/main/template-header.svg)

Deploy a **complete** Nextcloud on Railway: the official image (pinned), Postgres 18, Valkey for caching and file locking, and background jobs via cron. Most other Nextcloud templates are a single service with SQLite or no cache and no cron. This one is meant for real use.

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/deploy/nextcloud-2?referralCode=2_sIT9)

## ✨ Features

* Official `nextcloud` image (Apache, pinned, bumped by Renovate)
* **Postgres 18** (`ghcr.io/railwayapp-templates/postgres-ssl:18`) with a volume
* **Valkey** (Redis compatible) for `memcache.distributed`, `memcache.locking` (transactional file locking) and PHP sessions
* **Background jobs via cron** (`cron.php` every 5 minutes), background mode is set to *Cron* automatically
* Generated admin password and database/cache secrets, nothing to configure
* Trusted domains, `overwriteprotocol=https`, `overwritehost`, `overwrite.cli.url` and trusted proxies set for the Railway domain
* HSTS header, maintenance window, default phone region and server ID preset, so the admin overview shows no warnings
* Database indices and repairs are run after install and every upgrade
* Railway config as code via `railway.toml`

## 🏗️ Architecture

```mermaid
flowchart LR
    Client(["🌐 Client"]) -->|HTTPS| Edge["Railway Edge\nTLS termination"]
    Edge -->|"X-Forwarded-*"| NC
    subgraph Railway project
        NC["Nextcloud\nApache + PHP\n+ cron sidecar"] -->|"private network"| PG[("Postgres 18")]
        NC -->|"private network"| VK[("Valkey\ncache + locking")]
        NC --- V1[("Volume\n/var/www/html")]
        PG --- V2[("Volume")]
        VK --- V3[("Volume /data")]
    end
```

| Service | Image / source | Volume | Public |
|---|---|---|---|
| Nextcloud | `vergissberlin/railwayapp-nextcloud` (Dockerfile, based on `nextcloud:35.0.4-apache`) | `/var/www/html` | yes |
| Postgres | `ghcr.io/railwayapp-templates/postgres-ssl:18` | `/var/lib/postgresql/data` | no |
| Valkey | `valkey/valkey:9.2.2-alpine` | `/data` | no |

### Why is cron a sidecar and not a separate service?

Railway volumes cannot be shared between services. Nextcloud's cron job needs the same files (config, apps, data) as the web container, so `crond` runs next to Apache inside the Nextcloud container (`railway-entrypoint.sh`). The admin overview shows **Cron** as background job mode. Set `NEXTCLOUD_CRON_ENABLED=false` only if you run `cron.php` somewhere else.

## 🐍 How to Deploy

1. Click **Deploy on Railway**. All variables have working defaults.
2. Wait until all three services are green. The first start of Nextcloud takes 2-4 minutes (files are copied to the volume and the database is installed).
3. Open the public URL of the Nextcloud service.
4. Log in as `admin`. The password is the `NEXTCLOUD_ADMIN_PASSWORD` variable of the Nextcloud service. Change it after the first login.

> The admin variables are only used for the first installation. Changing them later does not change the existing account.

### Variables (Nextcloud service)

| Variable | Default | Description |
|---|---|---|
| `PORT` | `80` | Apache port. Don't change this. |
| `NEXTCLOUD_ADMIN_USER` | `admin` | Initial administrator (first install only). |
| `NEXTCLOUD_ADMIN_PASSWORD` | generated | Initial administrator password (first install only). |
| `NEXTCLOUD_TRUSTED_DOMAINS` | `${{RAILWAY_PUBLIC_DOMAIN}}` | Space separated trusted domains. Add your custom domain here. `healthcheck.railway.app` is always added. |
| `OVERWRITEPROTOCOL` | `https` | Railway terminates TLS. |
| `OVERWRITEHOST` | `${{RAILWAY_PUBLIC_DOMAIN}}` | Host used in generated URLs. Set it to your custom domain if you add one. |
| `OVERWRITECLIURL` | `https://${{RAILWAY_PUBLIC_DOMAIN}}` | URL used for links created by cron / `occ`. |
| `TRUSTED_PROXIES` | `100.64.0.0/10 fd12::/16` | Railway edge proxy ranges. |
| `POSTGRES_*` | reference to Postgres | Database connection (private network). |
| `REDIS_HOST`, `REDIS_HOST_PORT`, `REDIS_HOST_PASSWORD` | reference to Valkey | Cache, locking and sessions. |
| `DEFAULT_PHONE_REGION` | `DE` | ISO country code for phone numbers. **Change to your country.** |
| `MAINTENANCE_WINDOW_START` | `1` | UTC hour for heavy background jobs. |
| `PHP_MEMORY_LIMIT` | `512M` | PHP memory limit. |
| `PHP_UPLOAD_LIMIT` | `1G` | Upload limit. If you raise it above 1G also set `APACHE_BODY_LIMIT` (bytes). |
| `SERVER_ID` | `1` (optional) | Server ID, only relevant with several PHP servers. |

### Custom domain

1. Add the domain to the Nextcloud service in Railway.
2. Set `NEXTCLOUD_TRUSTED_DOMAINS` to `${{RAILWAY_PUBLIC_DOMAIN}} cloud.example.com`, `OVERWRITEHOST` to `cloud.example.com` and `OVERWRITECLIURL` to `https://cloud.example.com`.
3. Redeploy the Nextcloud service.

### Email

Add `SMTP_HOST`, `SMTP_PORT`, `SMTP_SECURE`, `SMTP_NAME`, `SMTP_PASSWORD`, `MAIL_FROM_ADDRESS` and `MAIL_DOMAIN` to the Nextcloud service (see the [official image docs](https://github.com/nextcloud/docker#auto-configuration-via-environment-variables)). The "email server not configured" hint in the admin overview disappears after the first test mail.

## 📄 Collabora Online (optional, not included)

Collabora is left out by default because it needs ~1-2 GB RAM. To add it:

1. Add a service from the image `collabora/code` (pinned tag) with the variables `aliasgroup1=https://${{Nextcloud.RAILWAY_PUBLIC_DOMAIN}}:443`, `extra_params=--o:ssl.enable=false --o:ssl.termination=true`, `dictionaries=en` and a public domain on port 9980.
2. In Nextcloud install the **Nextcloud Office** app and set the Collabora URL (Administration settings → Office) to the public domain of the Collabora service.
3. If the connection is refused, allow the Collabora host in `allow_local_remote_servers` / trusted domains.

## 🔄 Updates and upgrades

* The image tag in the `Dockerfile` is pinned. Renovate opens PRs for new versions.
* Nextcloud can only be upgraded **one major version at a time** (35 → 36, not 35 → 37). Renovate asks for approval on major bumps. Back up the volume and the database before a major upgrade.
* The upgrade (`occ upgrade`, indices, repairs) runs automatically on start.
* Postgres and Valkey majors need a dump / data migration. Their tags are pinned in the template.

## 💾 Backups

Back up the Nextcloud volume (`/var/www/html`) and the Postgres database together. Railway volume backups work for the volumes. A database dump (`pg_dump`) via the private network is recommended before upgrades.

## 💰 Resource estimate

Idle with a few users: Nextcloud ~250-400 MB RAM, Postgres ~100-200 MB, Valkey ~10-30 MB. Rough cost on Railway: about 5-10 $ per month (usage based). Volumes: Nextcloud needs ~1 GB for the application plus your files.

## 🪲 Bug Reporting

If you find a bug in the template for railway, you can [submit an issue](https://github.com/vergissberlin/railwayapp-nextcloud/issues/new) to the GitHub Repository. Even better you can submit a Pull Request with a fix.

## 🐳  Local Development

```bash
docker compose up -d --build
```

Open http://localhost:8080 and log in with `admin` / `change_password` (see `docker-compose.yml`).

## 💬 Support

Questions or feedback? Visit the [template forum on Railway Central Station](https://station.railway.com/templates).

<!-- footer -->
---

[![Airbyte](https://img.shields.io/badge/Airbyte-615EFF?style=for-the-badge&logo=airbyte&logoColor=white)](https://github.com/vergissberlin/railwayapp-airbyte) [![Apache Airflow](https://img.shields.io/badge/Apache%20Airflow-017CEE?style=for-the-badge&logo=apacheairflow&logoColor=white)](https://github.com/vergissberlin/railwayapp-airflow) [![CloudBeaver](https://img.shields.io/badge/CloudBeaver-382923?style=for-the-badge&logo=dbeaver&logoColor=white)](https://github.com/vergissberlin/railwayapp-cloudbeaver-ce) [![CodiMD](https://img.shields.io/badge/CodiMD-0F766E?style=for-the-badge&logo=markdown&logoColor=white)](https://github.com/vergissberlin/railwayapp-codimd) [![Django](https://img.shields.io/badge/Django-092E20?style=for-the-badge&logo=django&logoColor=white)](https://github.com/vergissberlin/railwayapp-django) [![Email Service](https://img.shields.io/badge/Email%20Service-2563EB?style=for-the-badge&logo=maildotru&logoColor=white)](https://github.com/vergissberlin/railwayapp-email) [![FastAPI](https://img.shields.io/badge/FastAPI-009688?style=for-the-badge&logo=fastapi&logoColor=white)](https://github.com/vergissberlin/railwayapp-fastapi) [![Flask](https://img.shields.io/badge/Flask-3fad48?style=for-the-badge&logo=flask&logoColor=white)](https://github.com/vergissberlin/railwayapp-flask) [![Flowise](https://img.shields.io/badge/Flowise-4F46E5?style=for-the-badge&logo=nodedotjs&logoColor=white)](https://github.com/vergissberlin/railwayapp-flowise) [![GitLab CE](https://img.shields.io/badge/GitLab%20CE-FC6D26?style=for-the-badge&logo=gitlab&logoColor=white)](https://github.com/vergissberlin/railwayapp-gitlab) [![Grafana](https://img.shields.io/badge/Grafana-F46800?style=for-the-badge&logo=grafana&logoColor=white)](https://github.com/vergissberlin/railwayapp-grafana) [![Home Assistant](https://img.shields.io/badge/Home%20Assistant-18BCF2?style=for-the-badge&logo=homeassistant&logoColor=white)](https://github.com/vergissberlin/railwayapp-homeassistant) [![InfluxDB](https://img.shields.io/badge/InfluxDB-22ADF6?style=for-the-badge&logo=influxdb&logoColor=white)](https://github.com/vergissberlin/railwayapp-influxdb) [![MJML](https://img.shields.io/badge/MJML-F45E43?style=for-the-badge&logo=mjml&logoColor=white)](https://github.com/vergissberlin/railwayapp-mjml) [![MongoDB](https://img.shields.io/badge/MongoDB-47A248?style=for-the-badge&logo=mongodb&logoColor=white)](https://github.com/vergissberlin/railwayapp-mongodb) [![Mosquitto MQTT](https://img.shields.io/badge/Mosquitto%20MQTT-3C5280?style=for-the-badge&logo=eclipsemosquitto&logoColor=white)](https://github.com/vergissberlin/railwayapp-mqtt) [![MySQL](https://img.shields.io/badge/MySQL-4479A1?style=for-the-badge&logo=mysql&logoColor=white)](https://github.com/vergissberlin/railwayapp-mysql) [![n8n](https://img.shields.io/badge/n8n-EA4B71?style=for-the-badge&logo=n8n&logoColor=white)](https://github.com/vergissberlin/railwayapp-n8n) [![Nextcloud](https://img.shields.io/badge/Nextcloud-0082C9?style=for-the-badge&logo=nextcloud&logoColor=white)](https://github.com/vergissberlin/railwayapp-nextcloud) [![Node.js](https://img.shields.io/badge/Node.js-339933?style=for-the-badge&logo=nodedotjs&logoColor=white)](https://github.com/vergissberlin/railwayapp-nodejs) [![Node-RED](https://img.shields.io/badge/Node-RED-8F0000?style=for-the-badge&logo=nodered&logoColor=white)](https://github.com/vergissberlin/railwayapp-nodered) [![OpenSearch](https://img.shields.io/badge/OpenSearch-005EB8?style=for-the-badge&logo=opensearch&logoColor=white)](https://github.com/vergissberlin/railwayapp-opensearch) [![Open WebUI](https://img.shields.io/badge/Open%20WebUI-D68E42?style=for-the-badge&logo=ollama&logoColor=white)](https://github.com/vergissberlin/railwayapp-openwebui) [![Operately](https://img.shields.io/badge/Operately-3185FF?style=for-the-badge&logo=operately&logoColor=white)](https://github.com/vergissberlin/railwayapp-operately) [![Outerbase Studio](https://img.shields.io/badge/Outerbase%20Studio-000000?style=for-the-badge&logo=outerbase&logoColor=white)](https://github.com/vergissberlin/railwayapp-outerbase-studio) [![PostgreSQL](https://img.shields.io/badge/PostgreSQL-4169E1?style=for-the-badge&logo=postgresql&logoColor=white)](https://github.com/vergissberlin/railwayapp-postgresql) [![Redis](https://img.shields.io/badge/Redis-DC382D?style=for-the-badge&logo=redis&logoColor=white)](https://github.com/vergissberlin/railwayapp-redis) [![TYPO3 CMS](https://img.shields.io/badge/TYPO3%20CMS-FF8700?style=for-the-badge&logo=typo3&logoColor=white)](https://github.com/vergissberlin/railwayapp-typo3)
