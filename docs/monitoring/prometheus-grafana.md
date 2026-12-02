# Prometheus & Grafana Monitoring Documentation

## Prometheus Configuration

### File Location
```
/home/ubuntu_xxvi/workspace/python-devops-project/prometheus/prometheus.yml
```

### Configuration
```yaml
global:
  scrape_interval: 15s

scrape_configs:
  - job_name: "node"
    static_configs:
      - targets: ["node-exporter:9100"]

  - job_name: "cadvisor"
    static_configs:
      - targets: ["cadvisor:8080"]
```

### Scrape Targets

| Job | Target | Port | Description |
|-----|--------|------|-------------|
| node | node-exporter | 9100 | Host infrastructure metrics |
| cadvisor | cadvisor | 8080 | Container resource metrics |

### Verification
```bash
# Check Prometheus health
curl http://127.0.0.1:9090/-/healthy

# List active targets
curl http://127.0.0.1:9090/api/v1/targets | jq '.data.activeTargets[] | {job: .labels.job, instance: .labels.instance, health: .health}'
```

Expected: Both targets show `health: "up"`

## Grafana Configuration

### Provisioned Datasource

**File:** `grafana/provisioning/datasources/datasource.yml`

```yaml
apiVersion: 1

datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true
```

### Grafana Config File

**File:** `grafana/grafana.ini` (not in Git, created at runtime)

Key settings:
- HTTP: 0.0.0.0:3000
- Domain: localhost
- Database: SQLite at `/var/lib/grafana/grafana.db`
- Anonymous auth: disabled
- Admin user: admin (password from env)

### Verification
```bash
# Check Grafana availability
curl http://127.0.0.1:3000/login

# Check datasource (requires auth)
# Via UI: Configuration → Data Sources
```

## Kimai Monitoring Dashboard

### Dashboard Name
**Kimai Monitoring**

### Panels

#### 1. CPU Usage
```promql
100 - (
  avg by(instance) (
    rate(node_cpu_seconds_total{job="node",mode="idle"}[5m])
  ) * 100
)
```
- Calculates CPU utilization from idle percentage
- Unit: Percent

#### 2. Memory Usage
```promql
(
  1 -
  (
    node_memory_MemAvailable_bytes{job="node"}
    /
    node_memory_MemTotal_bytes{job="node"}
  )
) * 100
```
- Calculates percentage memory utilization
- Unit: Percent

#### 3. Disk Usage
```promql
100 * (
  1 -
  (
    node_filesystem_avail_bytes{job="node"}
    /
    node_filesystem_size_bytes{job="node"}
  )
)
```
- Calculates filesystem utilization
- Unit: Percent

#### 4. Network Receive
```promql
sum by(device) (
  rate(node_network_receive_bytes_total{job="node"}[5m])
)
```
- Incoming network traffic
- Unit: Bytes/sec

#### 5. Network Transmit
```promql
sum by(device) (
  rate(node_network_transmit_bytes_total{job="node"}[5m])
)
```
- Outgoing network traffic
- Unit: Bytes/sec

## Grafana Alert Rules

### 1. Kimai High CPU Usage
- **Query:**
```promql
100 * (
  1 -
  avg(
    rate(node_cpu_seconds_total{
      job="node",
      mode="idle"
    }[5m])
  )
)
```
- **Condition:** Above 80
- **Pending Period:** 5 minutes
- **Evaluation Interval:** 10 seconds

### 2. Kimai Low Disk Space
- **Query:**
```promql
100 * (
  node_filesystem_avail_bytes{
    job="node",
    fstype!="",
    mountpoint!~"/proc.*|/sys.*|/dev.*"
  }
  /
  node_filesystem_size_bytes{
    job="node",
    fstype!="",
    mountpoint!~"/proc.*|/sys.*|/dev.*"
  }
)
```
- **Condition:** Below 20
- **Pending Period:** 5 minutes
- **Evaluation Interval:** 10 seconds

### 3. Kimai Application Health Failure
- **Description:** Monitors expected Kimai container via cAdvisor metrics
- **Trigger:** When Kimai container monitoring data unavailable
- **Pending Period:** 5 minutes
- **Evaluation Interval:** 10 seconds

### Alert Notification
- Contact point: Email (configured and tested)
- Notification verified working

## Metrics Available

### From Node Exporter (job="node")
- `node_cpu_seconds_total` - CPU time by mode
- `node_memory_MemTotal_bytes` - Total memory
- `node_memory_MemAvailable_bytes` - Available memory
- `node_filesystem_avail_bytes` - Available disk space
- `node_filesystem_size_bytes` - Total disk space
- `node_network_receive_bytes_total` - Network RX
- `node_network_transmit_bytes_total` - Network TX
- `node_load1`, `node_load5`, `node_load15` - Load averages

### From cAdvisor (job="cadvisor")
- `container_cpu_usage_seconds_total` - Container CPU
- `container_memory_usage_bytes` - Container memory
- `container_network_receive_bytes_total` - Container network RX
- `container_network_transmit_bytes_total` - Container network TX
- `container_fs_usage_bytes` - Container filesystem usage
- Per-container labels: `name`, `id`, `image`

## Access URLs

| Service | URL |
|---------|-----|
| Prometheus | http://127.0.0.1:9090 |
| Grafana | http://127.0.0.1:3000 |
| Prometheus Targets | http://127.0.0.1:9090/targets |
| Grafana Dashboards | http://127.0.0.1:3000/dashboards |
| Grafana Alerting | http://127.0.0.1:3000/alerting |

## Troubleshooting

### Prometheus Targets Down
```bash
# Check if exporters running
docker ps | grep -E "node-exporter|cadvisor"

# Check network connectivity from Prometheus
docker exec prometheus wget -qO- http://node-exporter:9100/metrics | head -5
docker exec prometheus wget -qO- http://cadvisor:8080/metrics | head -5
```

### Grafana No Data
1. Verify Prometheus datasource configured
2. Check datasource URL: `http://prometheus:9090`
3. Test query in Prometheus UI first
4. Check Grafana logs: `docker logs grafana`

### Alerts Not Firing
1. Check alert rule status in Grafana UI
2. Verify contact point configuration
3. Check evaluation interval (10s) and pending period (5m)
4. Test with `curl` to Prometheus to verify metric values

## Screenshots Reference

| Screenshot | File |
|------------|------|
| Grafana Dashboard | `screenshots/02-grafana-dashboard.png` |
| Grafana Alerts | `screenshots/03-grafana-alerts.png` |
| Prometheus Targets | `screenshots/04-prometheus-targets.png` |