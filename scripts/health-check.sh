#!/usr/bin/env bash
# Health Check Script for Kimai Infrastructure
# Read-only operations only. No modifications to running infrastructure.

set -euo pipefail

COMPOSE_PROJECT="python-devops-project"
COMPOSE_DIR="/home/ubuntu_xxvi/workspace/python-devops-project"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

check_pass=0
check_fail=0

print_header() {
    echo "=========================================="
    echo "  Kimai Infrastructure Health Check"
    echo "  Project: $COMPOSE_PROJECT"
    echo "  Directory: $COMPOSE_DIR"
    echo "=========================================="
    echo
}

print_result() {
    local status=$1
    local message=$2
    if [ "$status" = "PASS" ]; then
        echo -e "${GREEN}[PASS]${NC} $message"
        check_pass=$((check_pass + 1))
    else
        echo -e "${RED}[FAIL]${NC} $message"
        check_fail=$((check_fail + 1))
    fi
}

print_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

check_compose_config() {
    echo "--- Docker Compose Configuration ---"
    if docker compose --project-name "$COMPOSE_PROJECT" --project-directory "$COMPOSE_DIR" config --quiet 2>/dev/null; then
        print_result "PASS" "Docker Compose configuration is valid"
    else
        print_result "FAIL" "Docker Compose configuration validation failed"
    fi
    echo
}

check_containers() {
    echo "--- Container Status ---"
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
            local project=$(docker inspect "$container" --format '{{index .Config.Labels "com.docker.compose.project"}}' 2>/dev/null || echo "unknown")
            local health=$(docker inspect "$container" --format '{{.State.Health.Status}}' 2>/dev/null)
            [ -z "$health" ] && health="none"
            local status=$(docker inspect "$container" --format '{{.State.Status}}' 2>/dev/null || echo "unknown")

            if [ "$project" = "$COMPOSE_PROJECT" ]; then
                if [ "$status" = "running" ]; then
                    # Containers with health checks should be "healthy"; containers without health checks show "none" which is OK
                    if [ "$health" = "healthy" ] || [ "$health" = "none" ]; then
                        print_result "PASS" "$container: running (project: $project, health: $health)"
                    else
                        print_result "FAIL" "$container: running but unhealthy (health: $health)"
                    fi
                else
                    print_result "FAIL" "$container: not running (status: $status)"
                fi
            else
                print_result "FAIL" "$container: wrong compose project ($project, expected: $COMPOSE_PROJECT)"
            fi
        else
            print_result "FAIL" "$container: not found"
        fi
    done
    echo
}

check_http_endpoints() {
    echo "--- HTTP Endpoint Checks ---"

    # Kimai
    if curl -fs -o /dev/null -w "%{http_code}" http://127.0.0.1:8000/en/homepage 2>/dev/null | grep -q "^302$"; then
        print_result "PASS" "Kimai (http://127.0.0.1:8000) - HTTP 302 redirect"
    else
        local code=$(curl -fs -o /dev/null -w "%{http_code}" http://127.0.0.1:8000/en/homepage 2>/dev/null || echo "000")
        print_result "FAIL" "Kimai (http://127.0.0.1:8000) - HTTP $code"
    fi

    # Prometheus
    if curl -fs -o /dev/null -w "%{http_code}" http://127.0.0.1:9090/-/healthy 2>/dev/null | grep -q "^200$"; then
        print_result "PASS" "Prometheus (http://127.0.0.1:9090) - HTTP 200"
    else
        local code=$(curl -fs -o /dev/null -w "%{http_code}" http://127.0.0.1:9090/-/healthy 2>/dev/null || echo "000")
        print_result "FAIL" "Prometheus (http://127.0.0.1:9090) - HTTP $code"
    fi

    # Grafana
    if curl -fs -o /dev/null -w "%{http_code}" http://127.0.0.1:3000/login 2>/dev/null | grep -q "^200$"; then
        print_result "PASS" "Grafana (http://127.0.0.1:3000) - HTTP 200"
    else
        local code=$(curl -fs -o /dev/null -w "%{http_code}" http://127.0.0.1:3000/login 2>/dev/null || echo "000")
        print_result "FAIL" "Grafana (http://127.0.0.1:3000) - HTTP $code"
    fi
    echo
}

check_prometheus_targets() {
    echo "--- Prometheus Scrape Targets ---"
    local targets_json=$(curl -fs "http://127.0.0.1:9090/api/v1/targets" 2>/dev/null || echo '{"data":{"activeTargets":[]}}')
    local active_count=$(echo "$targets_json" | jq -r '.data.activeTargets | length' 2>/dev/null || echo "0")

    if [ "$active_count" -gt 0 ]; then
        print_result "PASS" "Prometheus has $active_count active scrape target(s)"
        echo "$targets_json" | jq -r '.data.activeTargets[] | "\(.labels.job): \(.health) - \(.scrapeUrl)"' 2>/dev/null | while read -r line; do
            echo "    $line"
        done
    else
        print_result "FAIL" "Prometheus has no active scrape targets"
    fi
    echo
}

check_volumes() {
    echo "--- Persistent Volumes ---"
    local volumes=(
        "python-devops-project_mariadb_data"
        "python-devops-project_kimai_var"
        "python-devops-project_kimai_public"
        "python-devops-project_grafana_data"
    )

    for vol in "${volumes[@]}"; do
        if docker volume inspect "$vol" >/dev/null 2>&1; then
            local mountpoint=$(docker volume inspect "$vol" --format '{{.Mountpoint}}' 2>/dev/null)
            print_result "PASS" "$vol exists at $mountpoint"
        else
            print_result "FAIL" "$vol not found"
        fi
    done
    echo
}

check_network() {
    echo "--- Docker Network ---"
    local network="python-devops-project_internal-network"
    if docker network inspect "$network" >/dev/null 2>&1; then
        print_result "PASS" "Network $network exists"
        local containers=$(docker network inspect "$network" --format '{{range $k, $v := .Containers}}{{$v.Name}} {{end}}' 2>/dev/null)
        echo "    Connected containers: $containers"
    else
        print_result "FAIL" "Network $network not found"
    fi
    echo
}

print_summary() {
    echo "=========================================="
    echo "  Health Check Summary"
    echo "=========================================="
    echo -e "${GREEN}Passed: $check_pass${NC}"
    echo -e "${RED}Failed: $check_fail${NC}"
    echo
    if [ "$check_fail" -eq 0 ]; then
        echo -e "${GREEN}All checks passed.${NC}"
        exit 0
    else
        echo -e "${RED}Some checks failed.${NC}"
        exit 1
    fi
}

main() {
    print_header
    check_compose_config
    check_containers
    check_http_endpoints
    check_prometheus_targets
    check_volumes
    check_network
    print_summary
}

main "$@"