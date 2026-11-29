#!/usr/bin/env bash
set -u
NS=cks-504
DIR=/tmp/cks-504

if ! command -v syft >/dev/null 2>&1 && ! command -v trivy >/dev/null 2>&1; then
  echo "Thiếu syft/trivy. Cài 1 trong 2: curl -sSfL https://raw.githubusercontent.com/anchore/syft/main/install.sh | sh -s -- -b /usr/local/bin   (hoặc trivy: https://trivy.dev/latest/getting-started/installation/)"
  exit 3
fi

kubectl delete namespace "$NS" --ignore-not-found --wait=true >/dev/null 2>&1
kubectl create namespace "$NS" >/dev/null
rm -rf "$DIR"; mkdir -p "$DIR"
kubectl create deployment legacy -n "$NS" --image=busybox:latest -- sleep 3600 >/dev/null
echo "[OK] Setup xong: deployment legacy (busybox:latest) trong $NS, thư mục $DIR."
