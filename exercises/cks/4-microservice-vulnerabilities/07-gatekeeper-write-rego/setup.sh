#!/usr/bin/env bash
set -u

if ! kubectl get crd constrainttemplates.templates.gatekeeper.sh >/dev/null 2>&1; then
  echo "[SKIP] Chưa cài Gatekeeper (thiếu CRD constrainttemplates.templates.gatekeeper.sh)."
  echo "Cài: kubectl apply -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/v3.17.1/deploy/gatekeeper.yaml"
  exit 3
fi

# dọn kết quả cũ của học viên nếu chạy lại
kubectl delete k8sblockprivileged cks407-block-privileged --ignore-not-found >/dev/null 2>&1
kubectl delete k8srequiredlabels cks407-require-team --ignore-not-found >/dev/null 2>&1
kubectl delete constrainttemplate k8sblockprivileged k8srequiredlabels --ignore-not-found >/dev/null 2>&1

kubectl get ns cks-407 >/dev/null 2>&1 || kubectl create ns cks-407
kubectl get ns cks-407-other >/dev/null 2>&1 || kubectl create ns cks-407-other
mkdir -p /tmp/cks-407

echo "Setup xong: ns cks-407 và cks-407-other. Hãy viết 2 ConstraintTemplate + 2 Constraint (ví dụ trong /tmp/cks-407/)."
