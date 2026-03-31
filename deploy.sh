#!/bin/bash
set -e

echo "============================================="
echo "  Modern Data Stack POC - Deployment"
echo "  Trade Finance Platform"
echo "============================================="

NAMESPACE="data-platform"
BASE_DIR="$(cd "$(dirname "$0")" && pwd)"

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC} $1"; }
warn()  { echo -e "${YELLOW}[WAIT]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; }

wait_for_pod() {
    local label=$1
    local timeout=${2:-120}
    warn "Waiting for pod with label app=$label to be ready (timeout: ${timeout}s)..."
    kubectl wait --for=condition=Ready pod -l app=$label -n $NAMESPACE --timeout=${timeout}s 2>/dev/null || {
        error "Pod $label not ready after ${timeout}s"
        kubectl get pods -n $NAMESPACE -l app=$label
        return 1
    }
    info "Pod $label is ready"
}

wait_for_job() {
    local job=$1
    local timeout=${2:-120}
    warn "Waiting for job $job to complete (timeout: ${timeout}s)..."
    kubectl wait --for=condition=Complete job/$job -n $NAMESPACE --timeout=${timeout}s 2>/dev/null || {
        warn "Job $job may still be running, continuing..."
    }
}

# ============================================
# Phase 0: Build/load local images (if needed)
# ============================================
echo ""
info "=== Phase 0: Building local images ==="

ICEBERG_REST_IMAGE="iceberg-rest-pg:latest"
ICEBERG_REST_DOCKERFILE_DIR="$BASE_DIR/docker/iceberg-rest-catalog"

if command -v docker >/dev/null 2>&1; then
    info "Building $ICEBERG_REST_IMAGE..."
    docker build -t "$ICEBERG_REST_IMAGE" "$ICEBERG_REST_DOCKERFILE_DIR"
else
    warn "docker not found; skipping local image build (Iceberg REST may fail if image isn't available)"
fi

# Best-effort import into the cluster runtime (kind/k3d/minikube). If this doesn't match
# your local cluster, Kubernetes will try pulling and may fail unless the image is in a registry.
NODES="$(kubectl get nodes --no-headers 2>/dev/null | awk '{print $1}' || true)"
if echo "$NODES" | grep -q '^kind-'; then
    if command -v kind >/dev/null 2>&1; then
        info "Detected kind; loading $ICEBERG_REST_IMAGE into kind nodes..."
        kind load docker-image "$ICEBERG_REST_IMAGE" || true
    else
        warn "Detected kind nodes but kind CLI not found; can't auto-load image"
    fi
elif echo "$NODES" | grep -q '^k3d-'; then
    if command -v k3d >/dev/null 2>&1; then
        K3D_CLUSTER="$(echo "$NODES" | head -n 1 | sed -E 's/^k3d-([^-]+)-.*/\1/')"
        info "Detected k3d (cluster: $K3D_CLUSTER); importing $ICEBERG_REST_IMAGE..."
        k3d image import "$ICEBERG_REST_IMAGE" -c "$K3D_CLUSTER" || true
    else
        warn "Detected k3d nodes but k3d CLI not found; can't auto-import image"
    fi
elif kubectl config current-context 2>/dev/null | grep -qi '^minikube$'; then
    if command -v minikube >/dev/null 2>&1; then
        info "Detected minikube; loading $ICEBERG_REST_IMAGE..."
        minikube image load "$ICEBERG_REST_IMAGE" || true
    else
        warn "Detected minikube context but minikube CLI not found; can't auto-load image"
    fi
else
    warn "Couldn't detect kind/k3d/minikube; if Iceberg REST image isn't in a registry, you may need to load it into your cluster manually"
fi

# ============================================
# Phase 1: Namespace + MinIO + REST Catalog
# ============================================
echo ""
info "=== Phase 1: Infrastructure ==="

info "Creating namespace..."
kubectl apply -f $BASE_DIR/k8s/namespace.yaml

info "Deploying MinIO..."
kubectl apply -f $BASE_DIR/k8s/minio/minio.yaml
wait_for_pod "minio" 120

info "Waiting for MinIO init job..."
wait_for_job "minio-init-buckets" 60

info "Deploying Iceberg REST Catalog + PostgreSQL..."
kubectl apply -f $BASE_DIR/k8s/iceberg-rest-catalog/catalog.yaml
wait_for_pod "postgres" 90
wait_for_pod "iceberg-rest-catalog" 120

# ============================================
# Phase 2: Trino
# ============================================
echo ""
info "=== Phase 2: Trino SQL Engine ==="

info "Deploying Trino coordinator + workers..."
kubectl apply -f $BASE_DIR/k8s/trino/trino.yaml
wait_for_pod "trino" 180

info "Checking Trino workers..."
sleep 10
WORKER_COUNT=$(kubectl get pods -n $NAMESPACE -l component=worker --field-selector=status.phase=Running --no-headers 2>/dev/null | wc -l)
info "Trino workers running: $WORKER_COUNT"

# ============================================
# Phase 3: Data Generation + Bronze Ingestion
# ============================================
echo ""
info "=== Phase 3: Data Generation + Ingestion ==="

info "Generating Trade Finance test data..."
python3 $BASE_DIR/scripts/generate_trade_finance_data.py

info "Setting up port-forward to Trino..."
kubectl port-forward svc/trino-coordinator 8080:8080 -n $NAMESPACE &
PF_PID=$!
sleep 5

info "Running bronze ingestion..."
TRINO_HOST=localhost TRINO_PORT=8080 DATA_DIR=/tmp/trade-finance-data \
    python3 $BASE_DIR/scripts/ingest_bronze.py

kill $PF_PID 2>/dev/null || true

# ============================================
# Phase 4: dbt Transformation
# ============================================
echo ""
info "=== Phase 4: dbt Transformation ==="

info "Setting up port-forward to Trino for dbt..."
kubectl port-forward svc/trino-coordinator 8080:8080 -n $NAMESPACE &
PF_PID=$!
sleep 5

cd $BASE_DIR/dbt/trade_finance

info "Installing dbt-trino..."
pip install dbt-trino --quiet 2>/dev/null

info "Running dbt seed (jurisdiction reference)..."
dbt seed --profiles-dir . --target dev 2>&1 | tail -5

info "Running dbt run (bronze → silver → gold)..."
dbt run --profiles-dir . --target dev 2>&1 | tail -20

info "Running dbt test (quality checks)..."
dbt test --profiles-dir . --target dev 2>&1 | tail -15

info "Generating dbt docs (catalogue + lineage)..."
dbt docs generate --profiles-dir . --target dev 2>&1 | tail -5

kill $PF_PID 2>/dev/null || true
cd $BASE_DIR

# ============================================
# Phase 5: Metabase + Monitoring
# ============================================
echo ""
info "=== Phase 5: Consumption + Observability ==="

info "Deploying Metabase..."
kubectl apply -f $BASE_DIR/k8s/metabase/metabase.yaml
wait_for_pod "metabase" 180

info "Deploying Prometheus + Grafana..."
kubectl apply -f $BASE_DIR/k8s/monitoring/monitoring.yaml
wait_for_pod "prometheus" 90
wait_for_pod "grafana" 90

# ============================================
# Summary
# ============================================
echo ""
echo "============================================="
echo "  POC Deployment Complete!"
echo "============================================="
echo ""
info "Services:"
echo "  MinIO Console:     http://localhost:30090  (minioadmin / minioadmin123)"
echo "  Trino UI:          kubectl port-forward svc/trino-coordinator 8080:8080 -n $NAMESPACE"
echo "  Metabase:          http://localhost:30300"
echo "  Grafana:           http://localhost:30301  (admin / admin123)"
echo "  dbt docs:          cd dbt/trade_finance && dbt docs serve --profiles-dir ."
echo ""
info "Quick test queries via Trino:"
echo "  kubectl exec -it deploy/trino-coordinator -n $NAMESPACE -- trino"
echo "  > SELECT * FROM iceberg.gold.fct_daily_transactions LIMIT 10;"
echo "  > SELECT * FROM iceberg.gold.dim_counterparties WHERE risk_category = 'HIGH';"
echo "  > SELECT * FROM iceberg.gold.fct_compliance_summary ORDER BY alert_count DESC;"
echo ""
info "All pods:"
kubectl get pods -n $NAMESPACE -o wide
