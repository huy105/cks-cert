#!/usr/bin/env bash
# Bài 6-04 setup: RuntimeClass gvisor sai handler + deployment kẹt
set -u
NS=cks-604

command -v kubectl >/dev/null 2>&1 || { echo "[MISSING] kubectl"; exit 3; }
if ! command -v runsc >/dev/null 2>&1; then
  echo "[MISSING] Chưa có gVisor (runsc) trên node này. Cài: https://gvisor.dev/docs/user_guide/install/ rồi 'runsc install && systemctl restart containerd' (xem https://gvisor.dev/docs/user_guide/containerd/quick_start/)"
  exit 3
fi
if ! grep -rqs 'runsc' /etc/containerd/ 2>/dev/null; then
  echo "[MISSING] containerd chưa có runtime handler runsc. Chạy 'runsc install && systemctl restart containerd' hoặc thêm [plugins.\"io.containerd.grpc.v1.cri\".containerd.runtimes.runsc] runtime_type=\"io.containerd.runsc.v1\" vào /etc/containerd/config.toml"
  exit 3
fi

kubectl create ns $NS --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl delete runtimeclass gvisor --ignore-not-found >/dev/null 2>&1

cat <<EOF | kubectl apply -f - >/dev/null
apiVersion: node.k8s.io/v1
kind: RuntimeClass
metadata:
  name: gvisor
handler: runsc-wrong
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: sandboxed-app
  namespace: $NS
spec:
  replicas: 1
  selector:
    matchLabels: {app: sandboxed-app}
  template:
    metadata:
      labels: {app: sandboxed-app}
    spec:
      runtimeClassName: gvisor
      containers:
      - name: web
        image: nginx:1.25-alpine
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: normal-app
  namespace: $NS
spec:
  replicas: 1
  selector:
    matchLabels: {app: normal-app}
  template:
    metadata:
      labels: {app: normal-app}
    spec:
      containers:
      - name: web
        image: nginx:1.25-alpine
EOF

echo "[OK] Đã tạo RuntimeClass gvisor (handler sai) và 2 deployment trong $NS."
