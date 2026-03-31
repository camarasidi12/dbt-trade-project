#!/usr/bin/env bash
# Forward Trino (in Kubernetes) to localhost so local tools (dbt, Python) can use host=localhost.
# Leave this running in a terminal, then run dbt with --target dev.
#
# Usage:
#   ./scripts/port_forward_trino.sh
#   TRINO_LOCAL_PORT=8081 ./scripts/port_forward_trino.sh   # if 8080 is already in use

set -euo pipefail
NAMESPACE="${NAMESPACE:-data-platform}"
LOCAL_PORT="${TRINO_LOCAL_PORT:-8080}"

echo "Forwarding trino-coordinator:${LOCAL_PORT} -> pod:8080 (namespace ${NAMESPACE})"
echo "Press Ctrl+C to stop."
exec kubectl port-forward "svc/trino-coordinator" "${LOCAL_PORT}:8080" -n "${NAMESPACE}"
