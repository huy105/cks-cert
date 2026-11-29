#!/usr/bin/env bash
set -u

if ! kubectl api-resources --api-group=admissionregistration.k8s.io 2>/dev/null | grep -q validatingadmissionpolicies; then
  echo "[SKIP] Cluster không có ValidatingAdmissionPolicy (cần K8s >= 1.30, hoặc bật feature gate/API ở bản cũ hơn)."
  exit 3
fi

kubectl get ns cks-403 >/dev/null 2>&1 || kubectl create ns cks-403
kubectl get ns cks-403-other >/dev/null 2>&1 || kubectl create ns cks-403-other

kubectl delete validatingadmissionpolicybinding cks403-deploy-guard-binding --ignore-not-found >/dev/null 2>&1
kubectl delete validatingadmissionpolicy cks403-deploy-guard --ignore-not-found >/dev/null 2>&1

echo "Setup xong: ns cks-403 và cks-403-other. Hãy tạo policy + binding."
