#!/usr/bin/env bash
# Status Script for Kimai Infrastructure
# Read-only operations only. Shows comprehensive status of the running stack.

set -euo pipefail

COMPOSE_PROJECT="python-devops-project"
COMPOSE_DIR="/home/ubuntu_xxvi/workspace/python-devops-project"

print_header() {
    echo "=========================================="
    echo "  Kimai Infrastructure Status Report"
    echo "  Project: $COMPOSE_PROJECT"
    echo "  Directory: $COMPOSE_DIR"
    echo "  Generated: $(date)"
    echo "=========================================="
    echo
}

print_section() {
    echo "--- $1 ---"
}

print_subsection() {
    echo "  $1"
}

main() {
    print_header

    # Docker Compose project info
    print_section "Docker Compose Project"
    docker compose --project-name "$COMPOSE_PROJECT" --project-directory "$COMPOSE_DIR" ps --format "table {{.Name}}\t{{.Status}}\t{{.Ports}}"
    echo

    # Container details
    print_section "Container Details"
    local containers=(
        "devops-mariadb"
        "kimai_app"
        "prometheus"
        "grafana"
        "node-exporter"
        "cadvisor"
    )

    for container in "${containers[@]}"; do
        if docker inspect "$container" >/dev/null 2>&1; then
            local image=$(docker inspect "$container" --format '{{.Config.Image}}' 2>/dev/null)
            local status=$(docker inspect "$container" --format '{{.State.Status}}' 2>/dev/null)
            local health=$(docker inspect "$container" --format '{{.State.Health.Status}}' 2>/dev/null || echo "none")
            local created=$(docker inspect "$container" --format '{{.Created}}' 2>/dev/null)
            local project=$(docker inspect "$container" --format '{{index .Config.Labels "com.docker.compose.project"}}' 2>/dev/null || echo "unknown")
            local service=$(docker inspect "$container" --format '{{index .Config.Labels "com.docker.compose.service"}}' 2>/dev/null || echo "unknown")

            print_subsection "$container"
            echo "    Service: $service"
            echo "    Project: $project"
            echo "    Image: $image"
            echo "    Status: $status"
            echo "    Health: $health"
            echo "    Created: $created"
        else
            print_subsection "$container (NOT FOUND)"
        fi
        echo
    done

    # Network
    print_section "Docker Network"
    local network="python-devops-project_internal-network"
    if docker network inspect "$network" >/dev/null 2>&1; then
        echo "Network: $network"
        docker network inspect "$network" --format '  Driver: {{.Driver}}' 2>/dev/null
        docker network inspect "$network" --format '  Scope: {{.Scope}}' 2>/dev/null
        docker network inspect "$network" --format '  Containers: {{range $k, $v := .Containers}}{{$v.Name}} ({{$v.IPv4Address}}) {{end}}' 2>/dev/null
    else
        echo "Network $network not found"
    fi
    echo

    # Volumes
    print_section "Persistent Volumes"
    local volumes=(
        "python-devops-project_mariadb_data"
        "python-devops-project_kimai_var"
        "python-devops-project_kimai_public"
        "python-devops-project_grafana_data"
    )

    for vol in "${volumes[@]}"; do
        if docker volume inspect "$vol" >/dev/null 2>&1; then
            local driver=$(docker volume inspect "$vol" --format '{{.Driver}}' 2>/dev/null)
            local mountpoint=$(docker volume inspect "$vol" --format '{{.Mountpoint}}' 2>/dev/null)
            local created=$(docker volume inspect "$vol" --format '{{.CreatedAt}}' 2>/dev/null)
            echo "  $vol"
            echo "    Driver: $driver"
            echo "    Mountpoint: $mountpoint"
            echo "    Created: $created"
        else
            echo "  $vol (NOT FOUND)"
        fi
    done
    echo

    # HTTP Endpoints
    print_section "HTTP Endpoint Status"
    # Use array of name|url|expected to avoid colon parsing issues
    endpoints=(
        "Kimai|http://127.0.0.1:8000/en/homepage|302"
        "Prometheus|http://127.0.0.1:9090/-/healthy|200"
        "Grafana|http://127.0.0.1:3000/login|200"
        "cAdvisor|http://127.0.0.1:8080|307"
    )
    for endpoint in "${endpoints[@]}"; do
        IFS='|' read -r name url expected <<< "$endpoint"
        code=$(curl -fs -o /dev/null -w "%{http_code}" "$url" 2>/dev/null || echo "000")
        if [ "$code" = "$expected" ]; then
            echo -e "  $name ($url): \033[0;32mHTTP $code\033[0m"
        else
            echo -e "  $name ($url): \033[0;31mHTTP $code (expected $expected)\033[0m"
        fi
    done
    echo

    # Prometheus targets
    print_section "Prometheus Scrape Targets"
    local targets_json=$(curl -fs "http://127.0.0.1:9090/api/v1/targets" 2>/dev/null || echo '{"data":{"activeTargets":[]}}')
    echo "$targets_json" | jq -r '.data.activeTargets[] | "\(.labels.job) -> \(.labels.instance) [\(.health)] \(.scrapeUrl)"' 2>/dev/null || echo "  Unable to fetch targets"
    echo

    # Grafana datasources
    print_section "Grafana Datasources"
    # This would require auth, so we just note the configured datasource from provisioning
    if [ -f "$COMPOSE_DIR/grafana/provisioning/datasources/datasource.yml" ]; then
        echo "  Configured via provisioning/datasources/datasource.yml:"
        grep -A 5 "datasources:" "$COMPOSE_DIR/grafana/provisioning/datasources/datasource.yml" | sed 's/^/    /'
    else
        echo "  Provisioning file not found"
    fi
    echo

    # Terraform containers (separate project)
    print_section "Terraform-Managed Containers (Separate Project)"
    local tf_containers=(
        "terraform-kimai-app"
        "terraform-devops-mariadb"
        "terraform-grafana"
        "terraform-prometheus"
    )
    for container in "${tf_containers[@]}"; do
        if docker inspect "$container" >/dev/null 2>&1; then
            local status=$(docker inspect "$container" --format '{{.State.Status}}' 2>/dev/null)
            local health=$(docker inspect "$container" --format '{{.State.Health.Status}}' 2>/dev/null || echo "none")
            local ports=$(docker inspect "$container" --format '{{range $p, $conf := .NetworkSettings.Ports}}{{if $conf}}{{(index $conf 0).HostIp}}:{{(index $conf 0).HostPort}}->{{$p}} {{end}}{{end}}' 2>/dev/null)
            echo "  $container: $status (health: $health) ports: $ports"
        else
            echo "  $container: not running"
        fi
    done
    echo

    # Environment
    print_section "Environment Configuration"
    if [ -f "$COMPOSE_DIR/.env" ]; then
        echo "  .env file exists at $COMPOSE_DIR/.env"
        echo "  Variables defined (values hidden):"
        grep -E '^[A-Z_]+=' "$COMPOSE_DIR/.env" | cut -d'=' -f1 | sort | sed 's/^/    /'
    else
        echo "  .env file not found at $COMPOSE_DIR/.env"
    fi
    echo

    # Git status
    print_section "Git Repository Status"
    if [ -d "$COMPOSE_DIR/.git" ]; then
        cd "$COMPOSE_DIR"
        echo "  Repository: $(git remote get-url origin 2>/dev/null || echo 'unknown')"
        echo "  Branch: $(git branch --show-current 2>/dev/null || echo 'unknown')"
        echo "  Last commit: $(git log -1 --oneline 2>/dev/null || echo 'unknown')"
        echo "  Status: $(git status --short 2>/dev/null | wc -l) files changed"
    else
        echo "  Not a git repository"
    fi
    echo

    echo "=========================================="
    echo "  Status Report Complete"
    echo "=========================================="
}

main "$@"