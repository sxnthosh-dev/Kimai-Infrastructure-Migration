# Troubleshooting Guide

## Common Issues & Solutions

---

### 1. Port Conflicts

**Symptoms:**
- `docker compose up` fails with "port already allocated"
- Services fail to start

**Diagnosis:**
```bash
# Check what's using the ports
ss -tlnp | grep -E "8000|3307|9090|3000|8080"

# Check Docker Compose status
docker compose --project-name python-devops-project ps
```

**Resolution:**
- Stop conflicting services
- Ensure no other Docker Compose projects use same ports
- Terraform stack uses different ports (8002, 3308, 9091, 3001)
- edge-fog-cloud project uses separate ports

---

### 2. Kimai Container Not Healthy

**Symptoms:**
- `docker inspect kimai_app` shows health: "unhealthy"
- HTTP 500/502 errors on http://127.0.0.1:8000

**Diagnosis:**
```bash
# Check Kimai logs
docker compose --project-name python-devops-project logs kimai

# Check health check directly
docker exec kimai_app curl -f http://127.0.0.1:8001

# Check database connectivity
docker exec kimai_app php bin/console doctrine:query:sql "SELECT 1"
```

**Common Causes & Fixes:**

| Cause | Fix |
|-------|-----|
| Database not ready | Ensure MariaDB health check passes first (`depends_on: condition: service_healthy`) |
| Wrong DATABASE_URL | Verify `.env` has correct `KIMAI_DB_*` values matching MariaDB |
| Missing APP_SECRET | Generate 32+ char secret: `openssl rand -hex 32` |
| Trusted hosts mismatch | Set `KIMAI_TRUSTED_HOSTS=^127\.0\.0\.1$|^localhost$` |
| Volume permissions | Check `kimai_var` volume permissions |

---

### 3. MariaDB Container Not Healthy

**Symptoms:**
- `docker inspect devops-mariadb` shows health: "unhealthy"
- Kimai fails to connect to database

**Diagnosis:**
```bash
# Check MariaDB logs
docker compose --project-name python-devops-project logs db

# Test MariaDB directly
docker exec devops-mariadb mariadb-admin ping -h localhost -u root -p"$MARIADB_ROOT_PASSWORD"

# Check database exists
docker exec devops-mariadb mariadb -u root -p"$MARIADB_ROOT_PASSWORD" -e "SHOW DATABASES;"
```

**Common Causes & Fixes:**

| Cause | Fix |
|-------|-----|
| Wrong root password | Ensure `MARIADB_ROOT_PASSWORD` in `.env` matches |
| Database not initialized | First run takes time; wait for health check retries |
| Volume corruption | Restore from backup in `backups/` |
| Port conflict | Ensure 3307 not used by another process |

---

### 4. Prometheus Targets Down

**Symptoms:**
- Prometheus UI shows targets as "DOWN"
- No metrics in Grafana

**Diagnosis:**
```bash
# Check target status
curl http://127.0.0.1:9090/api/v1/targets | jq '.data.activeTargets[] | {job: .labels.job, health: .health}'

# Check exporter containers
docker ps | grep -E "node-exporter|cadvisor"

# Test from Prometheus container
docker exec prometheus wget -qO- http://node-exporter:9100/metrics | head -5
docker exec prometheus wget -qO- http://cadvisor:8080/metrics | head -5
```

**Common Causes & Fixes:**

| Cause | Fix |
|-------|-----|
| Exporter containers stopped | `docker compose up -d node-exporter cadvisor` |
| Network issue | Verify all containers on `internal-network` |
| Wrong target in prometheus.yml | Check `prometheus/prometheus.yml` targets |
| Prometheus config not reloaded | Restart Prometheus: `docker compose restart prometheus` |

---

### 5. Grafana Issues

**Symptoms:**
- Grafana not accessible at http://127.0.0.1:3000
- "No data" in dashboards
- Datasource errors

**Diagnosis:**
```bash
# Check Grafana logs
docker logs grafana

# Check Grafana config
cat /home/ubuntu_xxvi/workspace/python-devops-project/grafana/grafana.ini

# Check provisioning
cat /home/ubuntu_xxvi/workspace/python-devops-project/grafana/provisioning/datasources/datasource.yml
```

**Common Causes & Fixes:**

| Cause | Fix |
|-------|-----|
| grafana.ini missing | Copy from reference or recreate |
| Datasource URL wrong | Should be `http://prometheus:9090` (internal) |
| Database locked | Restart Grafana container |
| Admin password | Check `GRAFANA_ADMIN_PASSWORD` in `.env` |

---

### 6. Volume Permission Issues

**Symptoms:**
- Kimai can't write to `var/` or `public/`
- Grafana can't write to database
- Backup/restore fails

**Diagnosis:**
```bash
# Check volume mountpoints
docker volume inspect python-devops-project_kimai_var
docker volume inspect python-devops-project_grafana_data

# Check permissions inside container
docker exec kimai_app ls -la /opt/kimai/var
docker exec grafana ls -la /var/lib/grafana
```

**Resolution:**
- Volumes created by Docker have correct permissions by default
- If manually modified, fix with:
```bash
docker exec kimai_app chown -R www-data:www-data /opt/kimai/var /opt/kimai/public
docker exec grafana chown -R grafana:grafana /var/lib/grafana
```

---

### 7. Secret/Environment Variable Issues

**Symptoms:**
- Services fail to start with config errors
- "Required secret is missing" in GitHub Actions

**Diagnosis:**
```bash
# Check .env exists and has values
cat /home/ubuntu_xxvi/workspace/python-devops-project/.env

# Check GitHub Actions secrets (in GitHub UI)
# Settings → Secrets and variables → Actions
```

**Required Variables:**
```
DB_PASSWORD
MARIADB_ROOT_PASSWORD
KIMAI_ADMIN_PASSWORD
KIMAI_APP_SECRET
GRAFANA_ADMIN_PASSWORD
GRAFANA_SECRET_KEY
```

**Note:** `KIMAI_DB_PASSWORD` = `DB_PASSWORD`, `KIMAI_DB_USER` = `devuser`, `KIMAI_DB_NAME` = `devops_db`

---

### 8. GitHub Actions Deployment Failures

**Symptoms:**
- Workflow fails on self-hosted runner
- "Container ownership verification failed"
- "Kimai health verification failed"

**Diagnosis:**
```bash
# On self-hosted runner, check containers
docker ps -a

# Verify project labels
docker inspect kimai_app --format '{{index .Config.Labels "com.docker.compose.project"}}'
```

**Common Causes & Fixes:**

| Cause | Fix |
|-------|-----|
| Wrong project name | Workflow uses `--project-name python-devops-project` |
| Containers recreated | Workflow uses `--no-recreate` to prevent this |
| Secrets not set | Add all 6 secrets to GitHub repository |
| Runner not connected | Check runner status in GitHub Actions settings |
| .env cleanup failed | Workflow has `if: always()` cleanup step |

---

### 9. Terraform Stack Conflicts

**Symptoms:**
- Port conflicts between Compose and Terraform stacks
- Terraform apply fails

**Resolution:**
- Compose stack ports: 8000, 3307, 9090, 3000, 8080
- Terraform stack ports: 8002, 3308, 9091, 3001
- They are designed to coexist
- Do not run both Kimai instances simultaneously if not needed

---

### 10. Database Backup/Restore Issues

**Symptoms:**
- Backup script fails
- Restore doesn't work

**Diagnosis:**
```bash
# Check backup files
ls -la /home/ubuntu_xxvi/workspace/python-devops-project/backups/

# Test database connection
docker exec devops-mariadb mariadb -u devuser -p"$DB_PASSWORD" devops_db -e "SELECT COUNT(*) FROM kimai2_users;"
```

**Backup Command (manual):**
```bash
docker exec devops-mariadb mariadb-dump -u root -p"$MARIADB_ROOT_PASSWORD" devops_db > backup.sql
```

**Restore Command (manual):**
```bash
docker exec -i devops-mariadb mariadb -u root -p"$MARIADB_ROOT_PASSWORD" devops_db < backup.sql
```

---

## Diagnostic Commands Reference

```bash
# Full stack status
bash /home/ubuntu_xxvi/actions-runner/_work/Kimai-Infrastructure-Migration/Kimai-Infrastructure-Migration/scripts/status.sh

# Health check
bash /home/ubuntu_xxvi/actions-runner/_work/Kimai-Infrastructure-Migration/Kimai-Infrastructure-Migration/scripts/health-check.sh

# Container resource usage
docker stats --no-stream

# Disk usage
df -h
docker system df

# Network inspection
docker network inspect python-devops-project_internal-network
```

---

## When to Seek Help

- Multiple services failing simultaneously
- Data loss suspected
- Security incident
- Infrastructure changes needed beyond this guide

Document the issue with:
1. `docker compose ps` output
2. Relevant logs (`docker compose logs <service>`)
3. Health check output
4. Steps already attempted