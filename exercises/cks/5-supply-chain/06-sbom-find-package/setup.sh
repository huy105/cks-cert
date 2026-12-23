#!/usr/bin/env bash
set -u
NS=cks-506
DIR=/tmp/cks-506

if ! command -v syft >/dev/null 2>&1 && ! command -v trivy >/dev/null 2>&1; then
  echo "Thiếu syft/trivy. Cài 1 trong 2: curl -sSfL https://raw.githubusercontent.com/anchore/syft/main/install.sh | sh -s -- -b /usr/local/bin   (hoặc trivy: https://trivy.dev/latest/getting-started/installation/)"
  exit 3
fi

kubectl delete namespace "$NS" --ignore-not-found --wait=true >/dev/null 2>&1
kubectl create namespace "$NS" >/dev/null || { echo "[ERR] không tạo được namespace $NS (cluster/webhook chưa sẵn sàng?), chạy lại setup"; exit 1; }
rm -rf "$DIR"; mkdir -p "$DIR"

kubectl apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: data-processor
  namespace: cks-506
spec:
  replicas: 1
  selector: {matchLabels: {app: data-processor}}
  template:
    metadata: {labels: {app: data-processor}}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
      - name: collector
        image: alpine:3.20.0
        command: ["sleep", "infinity"]
      - name: transformer
        image: alpine:3.19.1
        command: ["sleep", "infinity"]
      - name: exporter
        image: alpine:3.18.4
        command: ["sleep", "infinity"]
YAML
kubectl rollout status deploy/data-processor -n "$NS" --timeout=300s >/dev/null || { echo "[ERR] deployment chưa Ready"; exit 1; }
echo "[OK] Setup xong: deployment data-processor (3 container) trong $NS, thư mục $DIR."
