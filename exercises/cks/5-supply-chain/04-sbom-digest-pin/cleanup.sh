#!/usr/bin/env bash
set -u
kubectl delete namespace cks-504 --ignore-not-found --wait=false 2>/dev/null
rm -rf /tmp/cks-504
echo "[OK] Cleanup xong."
