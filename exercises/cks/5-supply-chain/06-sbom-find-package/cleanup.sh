#!/usr/bin/env bash
set -u
kubectl delete namespace cks-506 --ignore-not-found --wait=false 2>/dev/null
rm -rf /tmp/cks-506
echo "[OK] Cleanup xong."
