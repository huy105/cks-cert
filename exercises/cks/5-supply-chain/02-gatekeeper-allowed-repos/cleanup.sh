#!/usr/bin/env bash
set -u
kubectl delete k8sallowedrepos ns-allowed-repos --ignore-not-found 2>/dev/null
kubectl delete namespace cks-502 --ignore-not-found --wait=false 2>/dev/null
echo "[OK] Cleanup xong (ConstraintTemplate k8sallowedrepos được giữ lại)."
