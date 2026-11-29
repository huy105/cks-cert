#!/usr/bin/env bash
set -u
NS=cks-303
command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }

kubectl create ns "$NS" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl -n "$NS" apply -f - >/dev/null <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
spec:
  replicas: 2
  selector:
    matchLabels: {app: api}
  template:
    metadata:
      labels: {app: api}
    spec:
      containers:
      - name: app
        image: busybox:1.36
        command: ["sh","-c","mkdir -p /tmp/www && echo ok > /tmp/www/index.html && exec httpd -f -p 8080 -h /tmp/www"]
        ports:
        - containerPort: 8080
        securityContext:
          privileged: true
          allowPrivilegeEscalation: true
          capabilities:
            add: ["SYS_ADMIN"]
EOF
kubectl -n "$NS" rollout status deploy/api --timeout=120s >/dev/null 2>&1
echo "Setup xong: deployment api trong $NS (đang chạy privileged/root)."
