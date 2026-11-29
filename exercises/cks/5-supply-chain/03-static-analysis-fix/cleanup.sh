#!/usr/bin/env bash
set -u
kubectl delete namespace cks-503 --ignore-not-found --wait=false 2>/dev/null
rm -rf /tmp/cks-503
echo "[OK] Cleanup xong."
