#!/usr/bin/env bash
# Setup bài 1-04 (idempotent)
set -u
NS=cks-104
DIR=/tmp/cks-104

if ! command -v openssl >/dev/null 2>&1; then
  echo "[ERROR] Thiếu openssl. Cài: apt-get install -y openssl"
  exit 3
fi

mkdir -p "$DIR"
if [ ! -f "$DIR/tls.crt" ] || [ ! -f "$DIR/tls.key" ]; then
  openssl req -x509 -nodes -newkey rsa:2048 -days 30 \
    -keyout "$DIR/tls.key" -out "$DIR/tls.crt" \
    -subj "/CN=shop.cks.local/O=cks" \
    -addext "subjectAltName=DNS:shop.cks.local" >/dev/null 2>&1 \
  || openssl req -x509 -nodes -newkey rsa:2048 -days 30 \
    -keyout "$DIR/tls.key" -out "$DIR/tls.crt" -subj "/CN=shop.cks.local/O=cks" >/dev/null 2>&1
fi

kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl -n "$NS" delete ingress web --ignore-not-found >/dev/null 2>&1
kubectl -n "$NS" delete secret web-tls --ignore-not-found >/dev/null 2>&1

cat <<'EOF' | kubectl apply -n "$NS" -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata: {name: web}
spec:
  replicas: 1
  selector: {matchLabels: {app: web}}
  template:
    metadata: {labels: {app: web}}
    spec:
      containers:
        - {name: nginx, image: "nginx:1.25-alpine", ports: [{containerPort: 80}]}
---
apiVersion: v1
kind: Service
metadata: {name: web}
spec:
  type: ClusterIP
  selector: {app: web}
  ports: [{port: 80, targetPort: 80}]
EOF

# Secret sai kiểu (Opaque)
kubectl -n "$NS" create secret generic web-tls \
  --from-file=tls.crt="$DIR/tls.crt" --from-file=tls.key="$DIR/tls.key" >/dev/null

kubectl -n "$NS" rollout status deploy/web --timeout=120s
echo "Setup xong. Namespace: $NS ; cert/key: $DIR"
