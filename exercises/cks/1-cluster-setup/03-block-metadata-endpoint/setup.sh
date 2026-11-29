#!/usr/bin/env bash
# Setup bài 1-03 (idempotent)
set -u
NS=cks-103

kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl -n "$NS" delete networkpolicy --all >/dev/null 2>&1

cat <<'EOF' | kubectl apply -n "$NS" -f - >/dev/null
apiVersion: v1
kind: Pod
metadata: {name: web, labels: {app: web}}
spec:
  containers:
    - {name: nginx, image: "nginx:1.25-alpine", ports: [{containerPort: 80}]}
---
apiVersion: v1
kind: Service
metadata: {name: web}
spec:
  selector: {app: web}
  ports: [{port: 80, targetPort: 80}]
---
apiVersion: v1
kind: Pod
metadata: {name: app, labels: {app: app}}
spec:
  containers:
    - {name: bb, image: "busybox:1.36", command: ["sleep", "7200"]}
EOF

kubectl -n "$NS" wait --for=condition=Ready pod --all --timeout=120s
echo "Setup xong. Namespace: $NS"
