#!/usr/bin/env bash
set -u

if ! kubectl get crd constrainttemplates.templates.gatekeeper.sh >/dev/null 2>&1; then
  echo "[SKIP] Chưa cài Gatekeeper (thiếu CRD constrainttemplates.templates.gatekeeper.sh)."
  echo "Cài: kubectl apply -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/v3.17.1/deploy/gatekeeper.yaml"
  exit 3
fi

kubectl get ns cks-402 >/dev/null 2>&1 || kubectl create ns cks-402
kubectl get ns cks-402-other >/dev/null 2>&1 || kubectl create ns cks-402-other
mkdir -p /tmp/cks-402

# dọn kết quả cũ của học viên nếu chạy lại
kubectl delete k8sallowedrepos cks402-allowed-repos --ignore-not-found >/dev/null 2>&1
kubectl delete constrainttemplate k8sallowedrepos --ignore-not-found >/dev/null 2>&1

echo "Setup xong: ns cks-402 và cks-402-other. Hãy viết ConstraintTemplate + Constraint (ví dụ trong /tmp/cks-402/)."
