#!/usr/bin/env bash
set -u
NS=cks-409

if ! command -v openssl >/dev/null 2>&1; then
  echo "[SKIP] Thiếu openssl. Cài: sudo apt-get install -y openssl"
  exit 3
fi

kubectl delete ns "$NS" --ignore-not-found --wait=true >/dev/null 2>&1
kubectl create ns "$NS" || exit 1

rm -rf /tmp/cks-409
mkdir -p /tmp/cks-409
# MSYS_NO_PATHCONV: tránh Git Bash đổi "/CN=..." thành đường dẫn Windows
MSYS_NO_PATHCONV=1 openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj "/CN=api.cks-409.svc" \
  -keyout /tmp/cks-409/tls.key -out /tmp/cks-409/tls.crt 2>/dev/null || { echo "Không sinh được cert"; exit 1; }

kubectl -n "$NS" create serviceaccount api-sa
kubectl apply -n "$NS" -f - <<'EOF_YAML'
apiVersion: apps/v1
kind: Deployment
metadata: {name: api}
spec:
  replicas: 1
  selector: {matchLabels: {app: api}}
  template:
    metadata: {labels: {app: api}}
    spec:
      serviceAccountName: api-sa
      automountServiceAccountToken: true
      containers:
      - name: api
        image: busybox:1.36
        command: ["sleep", "36000"]
EOF_YAML

kubectl -n "$NS" rollout status deploy/api --timeout=90s
echo "Setup xong: namespace $NS, cert ở /tmp/cks-409/."
