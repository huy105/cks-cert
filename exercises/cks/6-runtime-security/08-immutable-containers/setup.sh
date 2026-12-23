#!/usr/bin/env bash
# Bài 6-08 setup: nhiều pod/deployment, một số không immutable
set -u
NS=cks-608
command -v kubectl >/dev/null 2>&1 || { echo "[MISSING] kubectl"; exit 3; }

kubectl create ns $NS --dry-run=client -o yaml | kubectl apply -f - >/dev/null || { echo "[ERROR] Không tạo được namespace $NS, chạy lại setup"; exit 1; }
kubectl -n $NS delete deploy web logger --ignore-not-found --wait=true >/dev/null 2>&1
kubectl -n $NS delete pod --all --wait=true --grace-period=1 >/dev/null 2>&1

# pod <name> <securityContext ctr1> [securityContext ctr2]
pod(){
  {
    printf 'apiVersion: v1\nkind: Pod\nmetadata: {name: %s, namespace: %s}\nspec:\n  terminationGracePeriodSeconds: 1\n  containers:\n' "$1" "$NS"
    printf '  - name: main\n    image: busybox:1.36\n    command: ["sleep", "36000"]\n    securityContext: %s\n' "$2"
    [ $# -ge 3 ] && printf '  - name: helper\n    image: busybox:1.36\n    command: ["sleep", "36000"]\n    securityContext: %s\n' "$3"
  } | kubectl apply -f - >/dev/null
}
pod api      '{readOnlyRootFilesystem: true}'
pod billing  '{}'
pod search   '{readOnlyRootFilesystem: true, privileged: true}'
pod payments '{readOnlyRootFilesystem: true, allowPrivilegeEscalation: false}' '{readOnlyRootFilesystem: true}'
pod reports  '{readOnlyRootFilesystem: true}' '{readOnlyRootFilesystem: false}'

cat <<YAML | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata: {name: web, namespace: $NS}
spec:
  replicas: 2
  selector: {matchLabels: {app: web}}
  template:
    metadata: {labels: {app: web}}
    spec:
      containers:
      - name: nginx
        image: nginx:1.25-alpine
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: logger, namespace: $NS}
spec:
  replicas: 1
  selector: {matchLabels: {app: logger}}
  template:
    metadata: {labels: {app: logger}}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
      - name: app
        image: busybox:1.36
        command: ["sh", "-c", "set -e; mkdir -p /var/log/app; while true; do date >> /var/log/app/app.log; date > /tmp/heartbeat; sleep 2; done"]
        securityContext:
          privileged: true
YAML
kubectl -n $NS wait --for=condition=Ready pod --all --timeout=150s >/dev/null || { echo "[ERROR] Pod chưa Ready, chạy lại setup"; exit 1; }

echo "[OK] Đã tạo 5 pod và 2 deployment trong $NS."
