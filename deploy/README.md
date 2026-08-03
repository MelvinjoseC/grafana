# Grafana Production Deployment Suite

This directory contains production-ready deployment configurations and operational scripts designed for running Grafana in high-availability and resilient enterprise environments.

## Directory Structure

```text
deploy/
├── docker-compose/          # Docker Compose configurations
│   ├── config/              # Service configuration templates
│   │   ├── alloy-config.alloy # Grafana Alloy river configuration
│   │   ├── grafana.ini      # Tuning parameters for Grafana
│   │   ├── nginx.conf       # Reverse proxy configuration
│   │   └── prometheus.yml   # Scraping metrics configuration
│   └── docker-compose.yml   # Multi-container docker compose manifest
├── kubernetes/              # Kubernetes manifests
│   ├── configmap.yaml       # ConfigMaps containing Grafana ini config
│   ├── deployment.yaml      # Deployment manifest (HA scaling + sidecar)
│   ├── hpa.yaml             # Horizontal Pod Autoscaling parameters
│   ├── ingress.yaml         # Ingress rules (SSL + Cert-Manager annotations)
│   ├── rbac.yaml            # ServiceAccount and config readers permissions
│   ├── secret.yaml          # Template for credentials
│   ├── service.yaml         # Internal ClusterIP service mapping
│   └── servicemonitor.yaml  # ServiceMonitor for Prometheus Operator
└── scripts/                 # Operational and automation scripts
    ├── backup.sh            # pg_dump backup with AWS S3 upload and retention
    ├── healthcheck.sh       # Service startup & readiness validation script
    └── restore.sh           # Drop database and import backup script
```

---

## 1. Kubernetes Deployment

To run Grafana in Kubernetes:

### Prerequisites
1. A running database (e.g., PostgreSQL). Set the hostname inside `configmap.yaml` under `[database]`.
2. Kubernetes Secrets containing database credentials and Grafana admin password (see `secret.yaml`).

### Installation
Apply the manifests to your cluster (target namespace `monitoring`):
```bash
kubectl apply -f kubernetes/secret.yaml
kubectl apply -f kubernetes/configmap.yaml
kubectl apply -f kubernetes/rbac.yaml
kubectl apply -f kubernetes/service.yaml
kubectl apply -f kubernetes/deployment.yaml
kubectl apply -f kubernetes/ingress.yaml
kubectl apply -f kubernetes/hpa.yaml
kubectl apply -f kubernetes/servicemonitor.yaml
```

### High Availability (HA) Design
- **Replicas**: Set to `2` by default. Can autoscale to `10` via the HorizontalPodAutoscaler.
- **Shared DB**: Requires a shared SQL database (PostgreSQL configured in `configmap.yaml`) so all replicas reference the same state.
- **Dynamic Configuration Sidecars**: Utilizes the `kiwigrid/k8s-sidecar` container to scan the namespace. Any ConfigMap containing the label `grafana_dashboard: "1"` or `grafana_datasource: "1"` will be automatically loaded into Grafana without restarting the pod.

---

## 2. Docker Compose (Observability Stack)

A self-contained production-like stack comprising Grafana, Postgres backend database, Prometheus, Loki, Grafana Alloy (log and metrics collector), and Nginx reverse proxy.

### Up and Running
Run the entire stack in detached mode:
```bash
cd docker-compose
docker compose up -d
```

Access Grafana at: `http://localhost` (exposes Nginx proxy on port 80).
Log in with credentials: `admin` / `admin`.

---

## 3. Operational Scripts

All operational scripts live under `deploy/scripts/` and have safety flags enabled.

### Database Backups (`backup.sh`)
Automates database backups and compresses the outputs. Supports local rotation and S3 exports.

Run manual backup:
```bash
./scripts/backup.sh
```

**Configurations via Environment Variables:**
- `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`: Target DB specs.
- `BACKUP_DIR`: Directory where backups are kept locally.
- `RETENTION_DAYS`: Number of days to keep local backups (default `7`).
- `S3_BUCKET`: Target S3 bucket path to enable S3 uploading (requires aws-cli configured).

### Database Restoring (`restore.sh`)
Safely drops the existing target database, recreates it, and imports a backup file.

Run restoration:
```bash
./scripts/restore.sh /tmp/grafana-backups/grafana_backup_XXXXXXXX.sql.gz
```

### Service Health Checks (`healthcheck.sh`)
Queries Grafana's `/api/health` endpoint, waits for DB initialization, and tests responsiveness. Used as a CI validation target.

Run verification:
```bash
GRAFANA_URL="http://localhost:3000" ./scripts/healthcheck.sh
```
