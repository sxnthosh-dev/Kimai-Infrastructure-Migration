# Kimai DevOps Time Tracking Platform

A containerized DevOps project that deploys and operates the open-source Kimai time-tracking application with MariaDB, Docker Compose, Terraform, Prometheus, Grafana, Docker Hub, and GitHub Actions.

This project demonstrates infrastructure provisioning, containerization, security configuration, monitoring, CI/CD, Docker image versioning, and application rollback — all running locally without cloud dependencies. Cloud-specific requirements that cannot be implemented locally are documented as limitations with future deployment mappings.

---

## Architecture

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
        +-------------------+-------------------+
        |                   |                   |
        v                   v                   v
     Kimai               MariaDB           Monitoring
   kimai_app          devops-mariadb          Stack
        |                   |              +----+----+
        |                   |              |         |
        |                   |              v         v
        |                   |         Prometheus   Grafana
        |                   |              |         |
        +-------------------+--------------+------> Alerts
```

---

## Technology Stack

| Area                     | Technology                          |
| ------------------------ | ----------------------------------- |
| Application              | Kimai                               |
| Database                 | MariaDB 11.2.2                      |
| Containerization         | Docker                              |
| Orchestration            | Docker Compose                      |
| Infrastructure as Code   | Terraform                           |
| Metrics                  | Prometheus                          |
| Host metrics             | Node Exporter                       |
| Container metrics        | cAdvisor                            |
| Visualization & Alerting | Grafana 10.4.0                      |
| Source Control           | Git / GitHub                        |
| CI/CD                    | GitHub Actions                      |
| Container Registry       | Docker Hub                          |

---

## Project Features

### Application

* Kimai time-tracking application
* MariaDB persistent database
* Dockerized application deployment
* HTTP health verification
* Persistent application volumes
* Restart policies

### Container Security

* Docker `no-new-privileges:true` for the Kimai container
* Database bound to localhost
* Application bound to localhost
* Prometheus and Grafana bound to localhost
* Credentials supplied through environment configuration
* `.env` and Terraform variable files excluded from Git
* Private Docker bridge network for service-to-service communication

> The official Kimai image's default user configuration is retained. The project Dockerfile is a thin wrapper around the official Kimai image and should not be described as a custom multi-stage or non-root Dockerfile.

### Monitoring

Prometheus collects infrastructure metrics from:

* Node Exporter (host-level metrics)
* cAdvisor (container-level metrics)

Grafana provides the **Kimai Monitoring** dashboard with panels for:

1. CPU Usage
2. Memory Usage
3. Disk Usage
4. Network Receive
5. Network Transmit

---

## Docker Image Versioning

The Kimai application uses versioned Docker images:

```text
sxnthosh/kimai-devops:1.0.0
```

A second test/release tag was also created:

```text
sxnthosh/kimai-devops:1.0.1
```

The image versioning workflow was tested successfully.

### Upgrade test

```text
1.0.0
  |
  v
1.0.1
  |
  +-- Container healthy
  +-- HTTP 302 response
  +-- Persistent volumes preserved
```

### Rollback test

```text
1.0.1
  |
  v
1.0.0
  |
  +-- Container healthy
  +-- HTTP 302 response
  +-- Persistent volumes preserved
```

The verified `1.0.0` image was pushed to Docker Hub and successfully pulled by the GitHub Actions deployment runner.

---

## CI/CD

GitHub Actions handles the CI/CD pipeline. The workflow performs:

1. Checkout
2. Docker Compose validation
3. Deployment on the self-hosted runner
4. Docker image pull
5. Docker Compose startup
6. Kimai readiness verification
7. Kimai container health verification
8. MariaDB health verification
9. Prometheus verification
10. Grafana verification
11. Deployment summary

The GitHub Actions workflow has executed successfully with a passing result.

### CI/CD flow

```text
Git push to main
       |
       v
GitHub Actions
       |
       v
Validate Docker Compose
       |
       v
Self-hosted runner
       |
       v
Pull versioned Docker images
       |
       v
docker compose up -d
       |
       +---- Kimai health
       +---- MariaDB health
       +---- Prometheus health
       +---- Grafana availability
       |
       v
Deployment successful
```

A `Jenkinsfile` is also maintained because Jenkins was part of the original project requirements. Jenkins itself was not executed in the local implementation.

---

## Environment Configuration

Create the local environment file from the example:

```bash
cp .env.example .env
```

The `.env` file must contain the required database, Kimai, and application secrets. Never commit `.env` to Git.

The repository `.gitignore` excludes:

```text
.env
terraform/*.tfvars
```

Secrets should never be pasted into source control, documentation, or public repositories.

---

## Running the Project

### 1. Clone the repository

```bash
git clone https://github.com/sxnthosh-dev/Kimai-Infrastructure-Migration.git
cd Kimai-Infrastructure-Migration
```

**Note:** The running Docker Compose project directory is `/home/ubuntu_xxvi/workspace/python-devops-project` with Compose project name `python-devops-project`. This repository contains the source configuration; the live stack runs from the workspace directory.

### 2. Configure environment variables

```bash
cp .env.example .env
```

Edit `.env` with appropriate local credentials.

### 3. Start the Docker Compose stack

```bash
docker compose up -d
```

### 4. Check the services

```bash
docker compose ps
```

Expected services:

```text
kimai_app
devops-mariadb
prometheus
grafana
node-exporter
cadvisor
```

### 5. Verify Kimai

```bash
curl -I http://127.0.0.1:8000
```

A successful deployment returns an HTTP redirect to the Kimai homepage:

```text
HTTP/1.1 302 Found
Location: /en/homepage
```

### 6. Stop the stack

```bash
docker compose stop
```

### 7. Start the existing stack again

```bash
docker compose start
```

> Avoid `docker compose down -v` unless you intentionally want to remove persistent Docker volumes.

---

## Service URLs

| Service       | URL                                     |
| ------------- | --------------------------------------- |
| Kimai         | `http://127.0.0.1:8000`                 |
| Prometheus    | `http://127.0.0.1:9090`                 |
| Grafana       | `http://127.0.0.1:3000`                 |
| cAdvisor      | `http://127.0.0.1:8080`                 |
| Node Exporter | Internal Docker network on port `9100`  |

Terraform-created infrastructure uses separate host ports:

| Service    | Terraform URL            |
| ---------- | ------------------------ |
| Kimai      | `http://127.0.0.1:8002`  |
| Prometheus | `http://127.0.0.1:9091`  |
| Grafana    | `http://127.0.0.1:3001`  |

---

## Terraform

Terraform provisions Docker-based local infrastructure.

Resources include:

* Docker network
* MariaDB
* Kimai
* Prometheus
* Grafana

Initialize Terraform:

```bash
cd terraform
terraform init
```

Validate:

```bash
terraform validate
```

Review the plan:

```bash
terraform plan -var-file="terraform.tfvars"
```

Apply infrastructure:

```bash
terraform apply -var-file="terraform.tfvars"
```

View outputs:

```bash
terraform output
```

Current Terraform outputs:

```text
kimai_url
kimai_health_url
prometheus_url
grafana_url
mariadb_host
docker_network
```

### Terraform backend limitation

The original requirements called for an S3 remote backend. This implementation uses local state because the project runs locally/on-premise.

---

## Monitoring

### Prometheus

Prometheus scrapes:

```text
node-exporter:9100
cadvisor:8080
```

Configuration file: `prometheus/prometheus.yml`

The `monitoring/prometheus.yml` file is empty (legacy).

### Grafana

Grafana uses Prometheus as its data source.

**Dashboard:** Kimai Monitoring

**Dashboard panels:**

* CPU Usage
* Memory Usage
* Disk Usage
* Network Receive
* Network Transmit

---

## Grafana Alerts

### Why Monitoring Alerts Matter

Alerts turn passive monitoring into active incident response. Without them, someone has to notice a problem on a dashboard — which only works if someone is watching. Configured alert rules evaluate metrics continuously and notify you when thresholds are crossed, giving you time to respond before users are affected.

### How Prometheus and Grafana Work Together for Alerting

Prometheus collects and stores time-series metrics. Grafana reads those metrics and evaluates alert rules on a defined schedule. When a rule's condition is met for the configured pending period, Grafana changes the alert state to "Firing" and sends notifications through configured contact points. In this project, Prometheus is the sole data source; Grafana handles rule evaluation and notification routing.

### Alert Rules Configured in This Project

Three alert rules are documented in `docs/monitoring/prometheus-grafana.md` and have been created in the Grafana UI (see screenshot `screenshots/03-grafana-alerts.png`). They are **not provisioned as code** — the Grafana provisioning directory (`grafana/provisioning/`) contains only the Prometheus datasource. Alert rules, dashboards, and contact points were configured manually in the Grafana UI.

| Rule Name | What It Detects | PromQL Expression | Condition | Pending Period | Evaluation Interval | Severity/Labels |
|-----------|-----------------|-------------------|-----------|----------------|---------------------|-----------------|
| **Kimai High CPU Usage** | Host CPU utilization exceeds 80% | `100 * (1 - avg(rate(node_cpu_seconds_total{job="node",mode="idle"}[5m])))` | Above 80 | 5 minutes | 10 seconds | Not configured in code |
| **Kimai Low Disk Space** | Available filesystem space drops below 20% | `100 * (node_filesystem_avail_bytes{job="node",fstype!="",mountpoint!~"/proc.*\|/sys.*\|/dev.*"} / node_filesystem_size_bytes{job="node",fstype!="",mountpoint!~"/proc.*\|/sys.*\|/dev.*"})` | Below 20 (20%) | 5 minutes | 10 seconds | Not configured in code |
| **Kimai Application Health Failure** | Kimai container stops reporting metrics via cAdvisor | Not documented (rule configured in Grafana UI only) | Not documented | 5 minutes | 10 seconds | Not configured in code |

### Notification Configuration

A Grafana email contact point has been configured in the UI. This is **not provisioned as code** — contact points live in Grafana's database (`grafana.db`) and are not exported to the provisioning directory. Notification delivery has not been independently verified.

### Viewing Configured Alert Rules in Grafana

1. Open Grafana at `http://127.0.0.1:3000`
2. Navigate to **Alerting → Alert rules**
3. The three rules listed above should appear with their current state (Normal, Pending, or Firing)

### Checking Prometheus Targets and Relevant Metrics

**Verify Prometheus targets are healthy:**

```bash
curl http://127.0.0.1:9090/api/v1/targets | jq '.data.activeTargets[] | {job: .labels.job, instance: .labels.instance, health: .health}'
```

Both `node` and `cadvisor` targets should show `"health": "up"`.

**Test the CPU alert query manually:**

```bash
curl -G 'http://127.0.0.1:9090/api/v1/query' --data-urlencode 'query=100 * (1 - avg(rate(node_cpu_seconds_total{job="node",mode="idle"}[5m])))'
```

**Test the disk space query:**

```bash
curl -G 'http://127.0.0.1:9090/api/v1/query' --data-urlencode 'query=100 * (node_filesystem_avail_bytes{job="node",fstype!="",mountpoint!~"/proc.*|/sys.*|/dev.*"} / node_filesystem_size_bytes{job="node",fstype!="",mountpoint!~"/proc.*|/sys.*|/dev.*"})'
```

### Troubleshooting an Alert That Is Not Firing

1. **Check the alert rule state in Grafana UI** — Alerting → Alert rules. Look for "Normal," "Pending," or "Firing" status.
2. **Verify the PromQL query returns data** — Run the query in Prometheus UI (`http://127.0.0.1:9090/graph`) or via the API calls above. If the query returns no data, the alert cannot evaluate.
3. **Confirm the pending period has elapsed** — Each rule waits 5 minutes after the condition is met before firing. A recent threshold breach may still be in the pending window.
4. **Check the evaluation interval** — Rules are evaluated every 10 seconds. If the Prometheus scrape interval (15s) is longer than the evaluation interval, some evaluations may see stale data.
5. **Verify the contact point** — Alerting → Contact points. Check that the email contact point is configured correctly.
6. **Check Grafana logs** — `docker logs grafana` may show evaluation errors or notification failures.

### Alerting Capabilities Not Verified

* Alert rules are not provisioned as code (no `grafana/provisioning/alerting/` or `dashboards/` directories)
* Contact point configuration is not version-controlled
* Notification delivery has not been independently verified
* Notification templates, mute timings, and silences are not documented
* No alerting integration with external systems (PagerDuty, Slack, Opsgenie, etc.)
* The "Kimai Application Health Failure" rule's exact PromQL query and condition are not documented in the repository

---

## Security

Security measures implemented in the local environment:

* Secrets stored in `.env`
* `.env` excluded from Git
* Terraform variable files excluded from Git
* MariaDB bound to `127.0.0.1`
* Kimai bound to `127.0.0.1`
* Prometheus bound to `127.0.0.1`
* Grafana bound to `127.0.0.1`
* Private Docker bridge network
* `no-new-privileges:true` on Kimai
* Container health checks
* Restart policies
* Versioned Docker images

### Cloud Security Limitations

The following cloud-specific controls are not deployed in the local environment:

* AWS IAM roles/policies
* AWS WAF
* AWS Security Groups
* Public Application Load Balancer
* Bastion host
* AWS Auto Scaling Groups
* AWS S3 remote Terraform backend

These requirements are documented in the architecture documents as future cloud deployment mappings.

---

## Docker Rollback Procedure

The project uses explicit Docker image versions rather than relying on an untracked application state.

To switch to a previously verified image version, update the Kimai image in `docker-compose.yml`:

```yaml
kimai:
  image: sxnthosh/kimai-devops:1.0.0
```

Then recreate only the Kimai service:

```bash
docker compose up -d --no-deps --force-recreate kimai
```

Verify:

```bash
docker inspect kimai_app --format='Image: {{.Config.Image}}'
```

Check health:

```bash
docker inspect kimai_app --format='Health: {{.State.Health.Status}}'
```

Check HTTP availability:

```bash
curl -I http://127.0.0.1:8000
```

The rollback from `1.0.1` to `1.0.0` was successfully tested.

---

## Backup and Rollback Safety

Normal deployments should not remove persistent volumes.

Avoid:

```bash
docker compose down -v
```

unless permanent removal of application/database data is intentionally required.

The normal deployment/rollback operation recreates the application container while retaining:

```text
kimai_var
kimai_public
mariadb_data
grafana_data
```

---

## Project Documentation

| Document | Purpose |
| -------- | ------- |
| `README.md` | Project overview and operating instructions |
| `docs/architecture/architecture.md` | Architecture diagram and component details |
| `docs/deployment/docker-compose.md` | Docker Compose deployment guide |
| `docs/monitoring/prometheus-grafana.md` | Prometheus & Grafana configuration deep dive |
| `docs/troubleshooting/common-issues.md` | Troubleshooting guide |
| `docs/interview-guide.md` | Portfolio demonstration guide |
| `docs/high-level-design.md` | High-level architecture |
| `docs/low-level-design.md` | Detailed technical design |
| `docs/final-completion.md` | Project completion summary |
| `docs/operations-runbook.md` | Operational procedures |
| `BACKUP_RESTORE.md` | Database backup and restore |
| `Dockerfile` | Kimai container image definition |
| `docker-compose.yml` | Local service orchestration |
| `Jenkinsfile` | Jenkins pipeline definition (reference) |
| `.github/workflows/ci.yml` | GitHub Actions CI/CD |
| `prometheus/prometheus.yml` | Prometheus configuration |
| `config/grafana/grafana.ini` | Grafana configuration (reference copy) |
| `grafana/provisioning/datasources/datasource.yml` | Grafana datasource provisioning |
| `terraform/` | Infrastructure as Code |
| `scripts/health-check.sh` | Read-only health verification script |
| `scripts/status.sh` | Read-only comprehensive status script |

---

## Project Structure

```text
Kimai-Infrastructure-Migration/
│
├── .github/
│   └── workflows/
│       └── ci.yml
│
├── config/
│   └── grafana/
│       └── grafana.ini
│
├── docs/
│   ├── architecture/
│   │   └── architecture.md
│   ├── deployment/
│   │   └── docker-compose.md
│   ├── monitoring/
│   │   └── prometheus-grafana.md
│   ├── troubleshooting/
│   │   └── common-issues.md
│   └── interview-guide.md
│
├── monitoring/
│   └── prometheus.yml (empty, legacy)
│
├── prometheus/
│   └── prometheus.yml
│
├── grafana/
│   └── provisioning/
│       └── datasources/
│           └── datasource.yml
│
├── terraform/
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── versions.tf
│   ├── moved.tf
│   ├── network.tf
│   ├── prometheus.yml
│   └── modules/
│       ├── network/
│       ├── database/
│       ├── fastapi/
│       ├── prometheus/
│       └── grafana/
│
├── scripts/
│   ├── health-check.sh
│   └── status.sh
│
├── screenshots/
│   ├── 01-kimai.png
│   ├── 02-grafana-dashboard.png
│   ├── 03-grafana-alerts.png
│   ├── 04-prometheus-targets.png
│   ├── 05-docker-compose.png
│   ├── 06-github-actions.png
│   └── 07-terraform-output.png
│
├── backups/
│
├── tests/
│
├── Dockerfile
├── docker-compose.yml
├── Jenkinsfile
├── BACKUP_RESTORE.md
├── .env.example
├── .dockerignore
├── .gitignore
└── README.md
```

**Note on directory structure:** The running Docker Compose project is located at `/home/ubuntu_xxvi/workspace/python-devops-project` (Compose project name: `python-devops-project`). This repository mirrors the configuration. Legacy files from the FastAPI development stage (alembic/, app/, Dockerfile.fastapi-legacy, Dockerfile.backup, requirements.txt, docker-compose.yml.before-*) are retained as project history.

---

## Verification Summary

The final implementation has been verified for:

```text
Git repository clean                 ✅
Docker Compose stack healthy         ✅
Kimai container healthy              ✅
MariaDB container healthy            ✅
Prometheus healthy                   ✅
Grafana reachable                    ✅
Terraform outputs available          ✅
Docker image 1.0.0 versioned         ✅
Docker image 1.0.1 upgrade tested    ✅
Rollback to 1.0.0 tested             ✅
Docker volumes preserved             ✅
Docker image pushed to Docker Hub    ✅
GitHub Actions CI/CD passed          ✅
Grafana alerts configured            ✅
Database backup/restore tested       ✅
```

---

## Cloud Deployment Considerations

The original assignment includes AWS/GCP-oriented infrastructure requirements.

This project intentionally uses a local/on-premise Docker implementation instead of provisioning paid cloud resources.

The architecture documents identify how the local components could map to cloud services in a future deployment:

* Docker services → cloud compute/container services
* Docker bridge network → cloud private networking
* Local persistent volumes → cloud managed storage
* Prometheus/Grafana → managed or self-hosted observability
* Local secrets → cloud secret management
* Local Terraform state → remote backend
* Local security controls → cloud IAM/security groups/WAF/load balancer

No AWS resources are claimed as deployed by this project.

---

# Project Screenshots & Evidence

## 1. Kimai Application
![Kimai Application](screenshots/01-kimai.png)

## 2. Grafana Monitoring Dashboard
![Grafana Dashboard](screenshots/02-grafana-dashboard.png)

## 3. Grafana Alert Rules
![Grafana Alerts](screenshots/03-grafana-alerts.png)

## 4. Prometheus Targets
![Prometheus Targets](screenshots/04-prometheus-targets.png)

## 5. Docker Compose Services
![Docker Containers](screenshots/05-docker-compose.png)

## 6. GitHub Actions CI/CD
![GitHub Actions](screenshots/06-github-actions.png)

## 7. Terraform Infrastructure
![Terraform Output](screenshots/07-terraform-output.png)

---

## License

This project is intended for educational, portfolio, and DevOps infrastructure demonstration purposes.
