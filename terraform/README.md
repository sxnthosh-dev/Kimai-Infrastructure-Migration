# Terraform Infrastructure

## Overview

This directory contains Terraform configuration for provisioning a local Docker-based infrastructure mirroring the Docker Compose stack. It uses the **Docker Terraform provider** instead of a cloud provider because the project runs locally/on-premise.

## Purpose

- Demonstrate Infrastructure as Code (IaC) practices
- Provide reproducible infrastructure definition
- Show Terraform module organization
- Document cloud deployment mappings (not deployed)

## Architecture

```text
Terraform-Managed Stack (Separate Ports)
┌─────────────────────────────────────────────┐
│  Docker Network: python-devops-terraform-network │
├─────────────┬─────────────┬─────────┬────────┤
│   MariaDB   │   Kimai     │Prometheus│ Grafana │
│  Port 3308  │  Port 8002  │ Port 9091│ Port 3001│
└─────────────┴─────────────┴─────────┴────────┘
```

**Key Point:** Terraform and Docker Compose stacks run simultaneously on different host ports to avoid conflicts.

## Module Structure

```
terraform/
├── main.tf              # Root module composition
├── variables.tf         # Input variables
├── outputs.tf           # Output values
├── versions.tf          # Provider versions
├── moved.tf             # Resource refactoring history
├── network.tf           # (Empty - legacy)
├── prometheus.yml       # (Legacy - 51 bytes)
└── modules/
    ├── network/         # Docker network
    ├── database/        # MariaDB container + volume
    ├── fastapi/         # Kimai container (legacy name)
    ├── prometheus/      # Prometheus container
    └── grafana/         # Grafana container
```

## Modules

### network
- Creates Docker bridge network: `python-devops-terraform-network`

### database
- Image: `mariadb:11.2.2`
- Container: `terraform-devops-mariadb`
- Volume: `python-devops-terraform-mariadb-data`
- Port: 3308 (host) → 3306 (container)
- Environment: `MARIADB_ROOT_PASSWORD`, `MARIADB_DATABASE`, `MARIADB_USER`, `MARIADB_PASSWORD`

### fastapi (Kimai)
- **Note:** Module retains name `fastapi` for state compatibility
- Deploys Kimai application (not FastAPI)
- Image: `kimai/kimai2:stable` (configurable via variable)
- Container: `terraform-kimai-app`
- Port: 8002 (host) → 8001 (container)
- Security: `no-new-privileges:true`
- Health check: `curl -f http://127.0.0.1:8001`
- Resources: 1GB memory, 1 CPU

### prometheus
- Image: `prom/prometheus:v2.51.0`
- Container: `terraform-prometheus`
- Port: 9091 (host) → 9090 (container)
- Config: Inline (scrapes node-exporter, cadvisor on Compose network)

### grafana
- Image: `grafana/grafana:10.4.0`
- Container: `terraform-grafana`
- Port: 3001 (host) → 3000 (container)
- Datasource: Prometheus (provisioned)

## Variables

Key variables (see `variables.tf`):
- `db_root_password` - MariaDB root password (sensitive)
- `kimai_db_password` - Kimai database password (sensitive)
- `kimai_app_secret` - Symfony app secret (sensitive)
- `kimai_admin_password` - Kimai admin password (sensitive)
- `network_name` - Docker network name (default: `python-devops-terraform-network`)

**Never commit `.tfvars` files with real values.**

## Outputs

```bash
terraform output
```

| Output | Description |
|--------|-------------|
| `kimai_url` | http://127.0.0.1:8002 |
| `kimai_health_url` | http://127.0.0.1:8002 |
| `prometheus_url` | http://127.0.0.1:9091 |
| `grafana_url` | http://127.0.0.1:3001 |
| `mariadb_host` | Container hostname on Terraform network |
| `docker_network` | Network name |

## Usage

### Initialize
```bash
cd terraform
terraform init
```

### Validate
```bash
terraform validate
```

### Plan (requires tfvars)
```bash
terraform plan -var-file="terraform.tfvars"
```

### Apply
```bash
terraform apply -var-file="terraform.tfvars"
```

### View Outputs
```bash
terraform output
```

### Destroy
```bash
terraform destroy -var-file="terraform.tfvars"
```

## State Management

- **Current:** Local state (`terraform.tfstate`)
- **Cloud Requirement:** AWS S3 backend with DynamoDB locking
- **Status:** Not implemented (local deployment only)
- **Documentation:** See `docs/architecture/architecture.md` Cloud Considerations

## Port Mapping Summary

| Service | Compose Port | Terraform Port |
|---------|--------------|----------------|
| Kimai | 8000 | 8002 |
| MariaDB | 3307 | 3308 |
| Prometheus | 9090 | 9091 |
| Grafana | 3000 | 3001 |

## Cloud Deployment Mappings

| Local (Terraform) | AWS Equivalent | GCP Equivalent |
|-------------------|----------------|----------------|
| Docker network | VPC + Subnets | VPC + Subnets |
| MariaDB container | RDS MariaDB | Cloud SQL MariaDB |
| Kimai container | ECS/Fargate/EC2 | Cloud Run/GKE |
| Prometheus container | AMP / EC2 | Managed Prometheus |
| Grafana container | EC2 / ECS | Cloud Run / GKE |
| Local volumes | EBS / EFS | Persistent Disks / Filestore |
| Local state | S3 + DynamoDB | GCS + Cloud Run |

## Limitations (Local Implementation)

1. **No AWS resources deployed** - All cloud mappings are design documentation
2. **No S3 backend** - Terraform uses local state
3. **No IAM roles/policies** - Local file permissions only
4. **No Security Groups** - Docker network isolation + localhost binding
5. **No ALB** - Direct port binding to 127.0.0.1
6. **No Auto Scaling** - Single container per service
7. **No WAF** - Not applicable locally

## Verification

Current running Terraform containers (check with `docker ps`):
- `terraform-kimai-app` (port 8002)
- `terraform-devops-mariadb` (port 3308)
- `terraform-grafana` (port 3001)
- `terraform-prometheus` (port 9091)

Access URLs:
- Kimai: http://127.0.0.1:8002
- Prometheus: http://127.0.0.1:9091
- Grafana: http://127.0.0.1:3001

## Related Documentation

- `../docs/architecture/architecture.md` - Full architecture
- `../docs/deployment/docker-compose.md` - Compose deployment (primary)
- `../docs/high-level-design.md` - High-level design
- `../docs/low-level-design.md` - Low-level design
- `../docs/final-completion.md` - Project completion summary