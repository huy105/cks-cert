#!/usr/bin/env bash
set -u
NS=cks-405

if ! command -v trivy >/dev/null 2>&1; then
  echo "[SKIP] Chưa cài trivy. Cài: curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sudo sh -s -- -b /usr/local/bin"
  exit 3
fi

kubectl delete ns "$NS" --ignore-not-found --wait=true >/dev/null 2>&1
kubectl create ns "$NS" || exit 1
rm -rf /tmp/cks-405
mkdir -p /tmp/cks-405

kubectl -n "$NS" create deployment web-old   --image=nginx:1.19
kubectl -n "$NS" create deployment cache-old --image=redis:5.0
kubectl -n "$NS" create deployment tools     --image=busybox:1.36 -- sleep 36000
kubectl -n "$NS" create deployment web-new   --image=nginx:1.27-alpine
kubectl -n "$NS" create deployment legacy-os --image=alpine:3.10 -- sleep 36000

echo "Setup xong: namespace $NS với 5 deployment. (Image có thể mất thời gian pull; không cần chờ Ready.)"
