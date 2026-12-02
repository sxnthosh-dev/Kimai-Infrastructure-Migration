# Docker Compose Deployment Guide

## Prerequisites

- Docker Engine 24.0+
- Docker Compose v2 (plugin)
- Git
- Access to Docker Hub (for pulling `sxnthosh/kimai-devops:1.0.0`)

## Project Directory

The running Docker Compose project is located at:
```
/home/ubuntu_xxvi/workspace/python-devops-project
```

**Compose Project Name:** `python-devops-project`

## Quick Start

### 1. Clone Repository (for reference)
```bash
git clone https://github.com/sxnthosh-dev/Kimai-Infrastructure-Migration.git
cd Kimai-Infrastructure-Migration
```

### 2. Configure Environment
```bash
cp .env.example .env
# Edit .env with your credentials
```

Required variables:
- `DB_PASSWORD` / `KIMAI_DB_PASSWORD` - Database user password
- `MARIADB_ROOT_PASSWORD` - MariaDB root password
- `KIMAI_ADMIN_PASSWORD` - Kimai admin password
- `KIMAI_APP_SECRET` - Symfony app secret (32+ chars)
- `GRAFANA_ADMIN_PASSWORD` - Grafana admin password
- `GRAFANA_SECRET_KEY` - Grafana secret key (32+ chars)

### 3. Start the Stack
```bash
cd /home/ubuntu_xxvi/workspace/python-devops-project
docker compose --project-name python-devops-project up -d
```

### 4. Verify Services
```bash
docker compose --project-name python-devops-project ps
```

Expected output:
```
NAME             STATUS                       PORTS
cadvisor         Up (healthy)                 127.0.0.1:8080->8080/tcp
devops-mariadb   Up (healthy)                 127.0.0.1:3307->3306/tcp
grafana          Up                           127.0.0.1:3000->3000/tcp
kimai_app        Up (healthy)                 127.0.0.1:8000->8001/tcp
node-exporter    Up                           9100/tcp
prometheus       Up                           127.0.0.1:9090->9090/tcp
```

### 5. Verify Application Endpoints
```bash
# Kimai (should return 302 redirect)
curl -I http://127.0.0.1:8000/en/homepage

# Prometheus
curl http://127.0.0.1:9090/-/healthy

# Grafana
curl http://127.0.0.1:3000/login
```

## Service Details

### Kimai
- **URL:** http://127.0.0.1:8000
- **Default Login:** admin@example.com / (from KIMAI_ADMIN_PASSWORD)
- **Container:** `kimai_app`
- **Image:** `sxnthosh/kimai-devops:1.0.0`
- **Health Check:** `curl -f http://127.0.0.1:8001`
- **Volumes:** `kimai_var`, `kimai_public`

### MariaDB
- **Host Port:** 3307 (bound to 127.0.0.1)
- **Container:** `devops-mariadb`
- **Image:** `mariadb:11.2.2`
- **Database:** `devops_db`
- **User:** `devuser`
- **Health Check:** `mariadb-admin ping`
- **Volume:** `mariadb_data`

### Prometheus
- **URL:** http://127.0.0.1:9090
- **Container:** `prometheus`
- **Image:** `prom/prometheus:v2.51.0`
- **Config:** `prometheus/prometheus.yml`
- **Scrape Targets:** node-exporter:9100, cadvisor:8080

### Grafana
- **URL:** http://127.0.0.1:3000
- **Default Login:** admin / (from GRAFANA_ADMIN_PASSWORD)
- **Container:** `grafana`
- **Image:** `grafana/grafana:10.4.0`
- **Config:** `grafana/grafana.ini` + provisioning
- **Volume:** `grafana_data`

### Node Exporter
- **Container:** `node-exporter`
- **Image:** `prom/node-exporter:v1.8.1`
- **Port:** 9100 (internal only)
- **Metrics:** CPU, memory, disk, network

### cAdvisor
- **URL:** http://127.0.0.1:8080
- **Container:** `cadvisor`
- **Image:** `gcr.io/cadvisor/cadvisor:v0.49.1`
- **Metrics:** Container resource usage

## Management Commands

### Stop Stack (Preserves Data)
```bash
docker compose --project-name python-devops-project stop
```

### Start Stopped Services
```bash
docker compose --project-name python-devops-project start
```

### View Logs
```bash
# All services
docker compose --project-name python-devops-project logs -f

# Specific service
docker compose --project-name python-devops-project logs -f kimai
```

### Check Health Status
```bash
docker inspect kimai_app --format='{{.State.Health.Status}}'
docker inspect devops-mariadb --format='{{.State.Health.Status}}'
```

### Validate Configuration
```bash
docker compose --project-name python-devops-project --project-directory /home/ubuntu_xxvi/workspace/python-devops-project config --quiet
```

## Image Versioning & Rollback

Current image: `sxnthosh/kimai-devops:1.0.0`

To rollback or upgrade:
```bash
# Edit docker-compose.yml to change image tag
# kimai:
#   image: sxnthosh/kimai-devops:1.0.0  # or 1.0.1

# Recreate only Kimai service
docker compose --project-name python-devops-project up -d --no-deps --force-recreate kimai

# Verify
docker inspect kimai_app --format='{{.Config.Image}}'
docker inspect kimai_app --format='{{.State.Health.Status}}'
curl -I http://127.0.0.1:8000
```

## Data Safety

**DO NOT USE:** `docker compose down -v` - This removes persistent volumes!

**Safe operations:**
- `docker compose stop` - Stops containers, keeps volumes
- `docker compose start` - Starts stopped containers
- `docker compose up -d --no-recreate` - Starts without recreating
- `docker compose up -d --force-recreate kimai` - Recreates only Kimai

## Troubleshooting Deployment

| Issue | Resolution |
|-------|------------|
| Port already in use | Check `docker compose ps` and `ss -tlnp`; ensure no conflicting services |
| Kimai not healthy | Check logs: `docker compose logs kimai`; verify database connectivity |
| MariaDB not healthy | Check logs: `docker compose logs db`; verify `.env` passwords |
| Prometheus targets down | Verify node-exporter and cadvisor containers running |
| Grafana not loading | Check `grafana/grafana.ini` exists; verify provisioning |

## GitHub Actions Deployment

The CI/CD pipeline deploys automatically on push to main:

1. Validates Compose syntax
2. Runs on self-hosted runner
3. Verifies container ownership (`com.docker.compose.project == "python-devops-project"`)
4. Creates `.env` from GitHub Secrets
5. Deploys with `--no-recreate`
6. Verifies Kimai health
7. Cleans up `.env`

Required GitHub Secrets:
- `DB_PASSWORD`
- `MARIADB_ROOT_PASSWORD`
- `KIMAI_ADMIN_PASSWORD`
- `KIMAI_APP_SECRET`
- `GRAFANA_ADMIN_PASSWORD`
- `GRAFANA_SECRET_KEY`

## Directory Structure

```
/home/ubuntu_xxvi/workspace/python-devops-project/
├── docker-compose.yml
├── .env                    # Not in Git
├── .env.example
├── prometheus/
│   └── prometheus.yml
├── grafana/
│   ├── grafana.ini         # Not in Git
│   └── provisioning/
│       └── datasources/
│           └── datasource.yml
├── backups/
├── scripts/
└── terraform/              # Separate infrastructure
```