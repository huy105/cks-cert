#!/usr/bin/env bash
set -u
kubectl delete namespace cks-505 --ignore-not-found --wait=false 2>/dev/null
rm -rf /tmp/cks-505
echo "[OK] Cleanup xong."
