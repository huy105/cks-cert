#!/usr/bin/env bash
set -u
NS=cks-303
command -v kubectl >/dev/null || { echo "[SKIP] kubectl not found"; exit 0; }
kubectl delete ns "$NS" --ignore-not-found --wait=false >/dev/null 2>&1
echo "Cleanup xong ($NS)."
