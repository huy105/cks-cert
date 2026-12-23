#!/usr/bin/env bash
set -u
kubectl delete validatingadmissionpolicybinding cks-508-image-policy-binding --ignore-not-found 2>/dev/null
kubectl delete validatingadmissionpolicy cks-508-image-policy --ignore-not-found 2>/dev/null
kubectl delete namespace cks-508 --ignore-not-found --wait=false 2>/dev/null
echo "[OK] Cleanup xong."
