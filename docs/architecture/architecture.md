# Architecture Documentation

## Overview

This document describes the architecture of the Kimai Infrastructure Migration project, a containerized DevOps environment for the Kimai time-tracking application.

## System Architecture

```text
                         Developer
                            |
                            v
                     Git / GitHub
                            |
                            v
                  GitHub Actions CI/CD
                            |
                            v
                       Docker Hub
                  Versioned Kimai Image
                            |
                 +----------+----------+
                 |                     |
                 v                     v
          Docker Compose          Terraform
          Local Deployment      Docker Infrastructure
                 |                     |
                 +----------+----------+
                            |
                     Docker Bridge Network
                        internal-network
                            |
            +---------------+---------------+
            |               |               |
            v               v               v
         Kimai           MariaDB         Monitoring
       kimai_app      devops-mariadb         Stack
            |               |            +----+----+
            |               |            |         |
            |               |            v         v
            |               |       Prometheus   Grafana
            |               |            |         |
            +---------------+------------+------> Alerts
```

## Component Details

### Application Layer

| Service | Image | Container Name | Host Port | Container Port | Network |
|---------|-------|----------------|-----------|----------------|---------|
| Kimai | `sxnthosh/kimai-devops:1.0.0` | `kimai_app` | 8000 | 8001 | internal-network |

**Kimai Configuration:**
- Based on official `kimai/kimai2:stable` image
- Dockerfile adds health check and exposes port 8001
- Security: `no-new-privileges:true`
- Restart policy: `unless-stopped`
- Health check: `curl -f http://127.0.0.1:8001`
- Persistent volumes: `kimai_var`, `kimai_public`
- Database connection: `mysql://devuser:****@db:3306/devops_db`

### Database Layer

| Service | Image | Container Name | Host Port | Container Port | Network |
|---------|-------|----------------|-----------|----------------|---------|
| MariaDB | `mariadb:11.2.2` | `devops-mariadb` | 3307 | 3306 | internal-network |

**MariaDB Configuration:**
- Database: `devops_db`
- User: `devuser`
- Root password: from environment
- Health check: `mariadb-admin ping`
- Persistent volume: `mariadb_data`
- Bound to `127.0.0.1` on host

### Monitoring Layer

| Service | Image | Container Name | Host Port | Container Port | Network |
|---------|-------|----------------|-----------|----------------|---------|
| Prometheus | `prom/prometheus:v2.51.0` | `prometheus` | 9090 | 9090 | internal-network |
| Grafana | `grafana/grafana:10.4.0` | `grafana` | 3000 | 3000 | internal-network |
| Node Exporter | `prom/node-exporter:v1.8.1` | `node-exporter` | internal | 9100 | internal-network |
| cAdvisor | `gcr.io/cadvisor/cadvisor:v0.49.1` | `cadvisor` | 8080 | 8080 | internal-network |

**Prometheus Configuration:**
- Scrape interval: 15s
- Targets: `node-exporter:9100`, `cadvisor:8080`
- Config: `prometheus/prometheus.yml`

**Grafana Configuration:**
- Datasource: Prometheus (provisioned)
- Dashboard: "Kimai Monitoring"
- Panels: CPU, Memory, Disk, Network RX/TX
- Alerts: High CPU, Low Disk, App Health
- Config: `grafana/grafana.ini` + provisioning

## Network Architecture

- **Network Name:** `internal-network`
- **Type:** Docker bridge network
- **Scope:** Local to Compose project
- **Service Communication:** Via service names (`db:3306`, `node-exporter:9100`, `cadvisor:8080`)
- **Host Access:** Services bound to `127.0.0.1` (localhost only)

## Security Architecture

- All secrets in `.env` (excluded from Git)
- Database bound to localhost (`127.0.0.1:3307`)
- Application bound to localhost (`127.0.0.1:8000`)
- Monitoring bound to localhost (`127.0.0.1:9090`, `127.0.0.1:3000`)
- Private Docker bridge network for inter-service communication
- Kimai container: `no-new-privileges:true`
- Health checks on all critical services
- Restart policies: `unless-stopped`

## Infrastructure as Code (Terraform)

Separate Terraform-managed infrastructure at different ports:

| Service | Host Port | Container Port |
|---------|-----------|----------------|
| Kimai | 8002 | 8001 |
| MariaDB | 3308 | 3306 |
| Prometheus | 9091 | 9090 |
| Grafana | 3001 | 3000 |

Terraform modules: network, database, kimai (fastapi), prometheus, grafana
State: Local (no S3 backend in local deployment)

## CI/CD Pipeline

**GitHub Actions Workflow:**
1. Validate Docker Compose syntax (ubuntu-latest)
2. Deploy on self-hosted runner:
   - Verify container ownership
   - Validate required secrets
   - Create `.env` from secrets
   - Validate Compose config
   - Deploy with `--no-recreate`
   - Verify Kimai health
   - Cleanup `.env` on completion

**Jenkinsfile:** Maintained for reference (not actively executed)

## Data Persistence

Docker Volumes:
- `mariadb_data` - MariaDB database files
- `kimai_var` - Kimai var directory (logs, cache, uploads)
- `kimai_public` - Kimai public assets
- `grafana_data` - Grafana database, dashboards, plugins

Backup archives in `backups/` directory.

## Service URLs

| Service | URL |
|---------|-----|
| Kimai | http://127.0.0.1:8000 |
| Prometheus | http://127.0.0.1:9090 |
| Grafana | http://127.0.0.1:3000 |
| cAdvisor | http://127.0.0.1:8080 |
| Node Exporter | Internal (9100) |

## Verified Implementation

All components verified operational:
- ✅ Kimai container healthy, HTTP 302 redirect
- ✅ MariaDB container healthy, database accessible
- ✅ Prometheus scraping node-exporter and cadvisor
- ✅ Grafana dashboards and alerts configured
- ✅ Docker Compose stack stable
- ✅ GitHub Actions deployment successful
- ✅ Docker image versioning (1.0.0, 1.0.1 tested)
- ✅ Rollback procedure tested
- ✅ Database backup/restore tested