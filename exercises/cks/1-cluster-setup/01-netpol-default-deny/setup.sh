#!/usr/bin/env bash
# Setup bài 1-01 (idempotent)
set -u
NS=cks-101

kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f - >/dev/null

# xoá policy cũ nếu chạy lại
kubectl -n "$NS" delete networkpolicy --all >/dev/null 2>&1

cat <<'EOF' | kubectl apply -n "$NS" -f - >/dev/null
apiVersion: v1
kind: Pod
metadata: {name: backend, labels: {app: backend}}
spec:
  containers:
    - {name: nginx, image: "nginx:1.25-alpine", ports: [{containerPort: 80}]}
---
apiVersion: v1
kind: Service
metadata: {name: backend}
spec:
  selector: {app: backend}
  ports: [{port: 80, targetPort: 80}]
---
apiVersion: v1
kind: Pod
metadata: {name: frontend, labels: {app: frontend}}
spec:
  containers:
    - {name: bb, image: "busybox:1.36", command: ["sleep", "7200"]}
---
apiVersion: v1
kind: Pod
metadata: {name: other, labels: {app: other}}
spec:
  containers:
    - {name: bb, image: "busybox:1.36", command: ["sleep", "7200"]}
EOF

kubectl -n "$NS" wait --for=condition=Ready pod --all --timeout=120s
echo "Setup xong. Namespace: $NS"
