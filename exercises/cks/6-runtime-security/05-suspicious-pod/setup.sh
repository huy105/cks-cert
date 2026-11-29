#!/usr/bin/env bash
# Bài 6-05 setup: 3 deployment, report-gen chạy process xmrig ẩn
set -u
NS=cks-605

command -v kubectl >/dev/null 2>&1 || { echo "[MISSING] kubectl"; exit 3; }
mkdir -p /root/cks-605 /root/cks-backup
rm -f /root/cks-605/suspicious-pod.txt

kubectl create ns $NS --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl -n $NS delete deploy frontend backend report-gen --ignore-not-found --wait=true >/dev/null 2>&1

cat <<EOF | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
  namespace: $NS
spec:
  replicas: 2
  selector:
    matchLabels: {app: frontend}
  template:
    metadata:
      labels: {app: frontend}
    spec:
      containers:
      - name: nginx
        image: nginx:1.25-alpine
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backend
  namespace: $NS
spec:
  replicas: 2
  selector:
    matchLabels: {app: backend}
  template:
    metadata:
      labels: {app: backend}
    spec:
      containers:
      - name: api
        image: busybox:1.36
        command: ["sleep", "36000"]
        securityContext:
          privileged: true
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: report-gen
  namespace: $NS
spec:
  replicas: 1
  selector:
    matchLabels: {app: report-gen}
  template:
    metadata:
      labels: {app: report-gen}
    spec:
      containers:
      - name: worker
        image: busybox:1.36
        command: ["sh", "-c", "cp /bin/busybox /tmp/.xmrig; /tmp/.xmrig sleep 7200 & exec sleep 36000"]
EOF

for d in frontend backend report-gen; do kubectl -n $NS rollout status deploy/$d --timeout=120s >/dev/null 2>&1; done
kubectl -n $NS get pods -l app=report-gen -o jsonpath='{.items[0].metadata.name}' > /root/cks-backup/605-bad-pod

echo "[OK] Đã tạo 3 deployment trong $NS."
