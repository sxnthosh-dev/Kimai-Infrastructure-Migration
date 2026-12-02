# Interview Demonstration Guide

## Project Overview for Portfolio Presentation

**Project Name:** Kimai Infrastructure Migration
**GitHub:** https://github.com/sxnthosh-dev/Kimai-Infrastructure-Migration
**Live Demo:** Running on local Ubuntu/WSL2 machine

---

## What to Show (Implemented & Verified)

### 1. Running Application Stack
**Command:** `docker compose --project-name python-devops-project ps`

Show all 6 containers healthy:
- kimai_app (Kimai time-tracking)
- devops-mariadb (MariaDB 11.2.2)
- prometheus (metrics collection)
- grafana (visualization & alerting)
- node-exporter (host metrics)
- cadvisor (container metrics)

### 2. Live Application Access
- **Kimai:** http://127.0.0.1:8000 → Login with demo credentials
- **Prometheus:** http://127.0.0.1:9090 → Targets page showing UP status
- **Grafana:** http://127.0.0.1:3000 → Kimai Monitoring dashboard
- **cAdvisor:** http://127.0.0.1:8080 → Container metrics

### 3. Health Check Script
**Command:** `bash scripts/health-check.sh`

Shows automated verification of:
- Docker Compose config validity
- All 6 containers running with correct project label
- HTTP endpoints responding (302, 200, 200)
- Prometheus scrape targets UP
- Persistent volumes exist
- Docker network configured

### 4. Status Script
**Command:** `bash scripts/status.sh`

Comprehensive status report including:
- Container details (image, status, health, project labels)
- Network topology
- Volume mountpoints
- HTTP endpoint status codes
- Prometheus targets detail
- Grafana datasource config
- Terraform stack status (separate)
- Git repository status

### 5. Monitoring Dashboard (Grafana)
Show the **Kimai Monitoring** dashboard with 5 panels:
1. CPU Usage (PromQL from node-exporter)
2. Memory Usage
3. Disk Usage
4. Network Receive
5. Network Transmit

### 6. Alert Rules (Grafana)
Show 3 configured alerts:
1. **Kimai High CPU Usage** - >80% for 5min
2. **Kimai Low Disk Space** - <20% for 5min
3. **Kimai Application Health Failure** - container missing for 5min

Demonstrate: Alerting → Contact points → Email notification (tested)

### 7. Prometheus Targets
**URL:** http://127.0.0.1:9090/targets

Show both scrape targets UP:
- node-exporter:9100
- cadvisor:8080

### 8. GitHub Actions CI/CD
**Show in GitHub UI:**
- Workflow file: `.github/workflows/ci.yml`
- Successful run on main branch
- Stages: Validate → Deploy (self-hosted) → Verify
- Key features:
  - Container ownership verification
  - Secret validation before deploy
  - `--no-recreate` preserves running containers
  - Health verification with retry logic
  - Cleanup on failure (`if: always()`)

### 9. Docker Image Versioning
**Show:**
- Image: `sxnthosh/kimai-devops:1.0.0` on Docker Hub
- Upgrade test: 1.0.0 → 1.0.1 (healthy, volumes preserved)
- Rollback test: 1.0.1 → 1.0.0 (healthy, volumes preserved)
- Command: `docker compose up -d --no-deps --force-recreate kimai`

### 10. Infrastructure as Code (Terraform)
**Show:**
- Directory: `terraform/`
- Modules: network, database, kimai (fastapi), prometheus, grafana
- Outputs: kimai_url, prometheus_url, grafana_url, mariadb_host, docker_network
- Separate ports from Compose stack (8002, 3308, 9091, 3001)
- Local state (no AWS S3 backend - documented limitation)

### 11. Security Configuration
**Show in configs:**
- `.env` excluded from Git (`.gitignore`)
- `.env.example` with placeholders only
- All services bound to `127.0.0.1` (not 0.0.0.0)
- Private Docker network (`internal-network`)
- Kimai: `no-new-privileges:true`
- Health checks on all critical services
- Terraform variables marked `sensitive = true`

### 12. Backup & Restore
**Show:**
- `BACKUP_RESTORE.md` documentation
- Backup archives in `backups/`
- MariaDB persistent volume (`mariadb_data`)
- Kimai persistent volumes (`kimai_var`, `kimai_public`)
- Tested restore procedure

---

## What to Explain (Architecture Decisions)

### Why Docker Compose + Terraform?
- **Compose:** Operational deployment, simple, proven
- **Terraform:** IaC demonstration, reproducible infra, module practice
- Both run simultaneously on different ports (no conflict)

### Why Local/On-Premise Not AWS?
- Cost-effective for portfolio demonstration
- All patterns transferable to cloud
- Cloud mappings documented in `docs/architecture/architecture.md` and `docs/high-level-design.md`

### Why Kimai (not custom app)?
- Real-world open-source application
- Demonstrates: PHP/Symfony, MariaDB, migrations, admin UI
- Production-grade complexity for monitoring/alerting

### Monitoring Design Choices
- **Node Exporter:** Host-level metrics (CPU, RAM, disk, network)
- **cAdvisor:** Container-level metrics (per-container resources)
- **Prometheus:** Pull model, service discovery via static config
- **Grafana:** Provisioned datasource, dashboard as code

### CI/CD Design
- Self-hosted runner (demonstrates on-prem deployment)
- `--no-recreate` = zero-downtime for unchanged services
- Secret injection at runtime (not in repo)
- Health verification before marking deploy success

---

## What's Planned / Future Work (Be Honest)

| Feature | Status | Notes |
|---------|--------|-------|
| AWS/GCP deployment | Not implemented | Documented as cloud mappings |
| S3 Terraform backend | Not implemented | Local state only |
| ELK centralized logging | Not implemented | Docker logs only |
| AWS WAF/ALB/IAM/ASG | Not implemented | Documented as limitations |
| Kubernetes migration | Not implemented | Compose/Terraform only |
| Automated backup schedule | Manual only | Cron/systemd timer needed |
| TLS/HTTPS | Not configured | Local dev only |
| Multi-node HA | Demo only (2 Kimai + nginx in old config) | Shared storage needed for production |

---

## Demo Flow (5-10 minutes)

1. **Start:** `bash scripts/health-check.sh` → All green
2. **Show Stack:** `docker compose ps` → 6 healthy containers
3. **Open Kimai:** http://127.0.0.1:8000 → Login, create timesheet
4. **Open Grafana:** http://127.0.0.1:3000 → Dashboard, Alerts
5. **Open Prometheus:** http://127.0.0.1:9090 → Targets, Query CPU
6. **Show CI/CD:** GitHub Actions → Latest run → Logs
7. **Show Terraform:** `cd terraform && terraform output`
8. **Show Code:** `docker-compose.yml`, `prometheus.yml`, `grafana/provisioning/`
9. **Explain Security:** `.gitignore`, `.env.example`, localhost binding
10. **Q&A:** Reference docs for deep dives

---

## Key Talking Points

- **Production practices:** Health checks, restart policies, persistent volumes, secrets management
- **Observability:** Full stack monitoring + alerting with real metrics
- **CI/CD:** GitHub Actions with self-hosted runner, safe deployment patterns
- **IaC:** Terraform modules, separate environments, documented limitations
- **Reliability:** Versioned images, tested rollback, backup procedures
- **Security:** Network isolation, localhost binding, no-new-privileges, secret handling
- **Documentation:** Comprehensive docs for architecture, deployment, monitoring, troubleshooting

---

## Files to Reference During Demo

| File | Purpose |
|------|---------|
| `docker-compose.yml` | Main stack definition |
| `.github/workflows/ci.yml` | CI/CD pipeline |
| `prometheus/prometheus.yml` | Scrape config |
| `grafana/provisioning/datasources/datasource.yml` | Datasource as code |
| `docs/architecture/architecture.md` | Architecture diagram & details |
| `docs/deployment/docker-compose.md` | Deployment guide |
| `docs/monitoring/prometheus-grafana.md` | Monitoring deep dive |
| `docs/troubleshooting/common-issues.md` | Operational knowledge |
| `scripts/health-check.sh` | Automation example |
| `terraform/main.tf` | IaC root module |
| `BACKUP_RESTORE.md` | Data safety procedures |