#!/usr/bin/env bash
set -u
NS=cks-406
OUT=cks-406-out

if ! kubectl get crd peerauthentications.security.istio.io >/dev/null 2>&1; then
  echo "[SKIP] Chưa cài Istio (thiếu CRD peerauthentications.security.istio.io)."
  echo "Cài (cần khoảng 2GB RAM trống): curl -L https://istio.io/downloadIstio | sh - && ./istio-*/bin/istioctl install --set profile=minimal -y"
  exit 3
fi

kubectl delete ns "$NS" "$OUT" --ignore-not-found --wait=true >/dev/null 2>&1
kubectl create ns "$NS" || exit 1
kubectl create ns "$OUT" || exit 1

client() {
  cat <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata: {name: client}
spec:
  replicas: 1
  selector: {matchLabels: {app: client}}
  template:
    metadata: {labels: {app: client}}
    spec:
      containers:
      - name: client
        image: curlimages/curl
        command: ["sleep", "36000"]
YAML
}
client | kubectl apply -n "$NS" -f -
client | kubectl apply -n "$OUT" -f -

kubectl apply -n "$NS" -f - <<'YAML'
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
      - name: web
        image: nginx:1.25-alpine
        ports: [{containerPort: 80}]
---
apiVersion: v1
kind: Service
metadata: {name: web}
spec:
  selector: {app: web}
  ports: [{name: http, port: 80, targetPort: 80}]
---
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata: {name: default}
spec:
  mtls: {mode: PERMISSIVE}
YAML

kubectl -n "$NS" rollout status deploy/web --timeout=120s
kubectl -n "$NS" rollout status deploy/client --timeout=120s
kubectl -n "$OUT" rollout status deploy/client --timeout=120s
echo "Setup xong: namespace $NS (chưa inject, PERMISSIVE) và $OUT (ngoài mesh)."
