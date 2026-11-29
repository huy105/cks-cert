#!/usr/bin/env bash
set -u
NS=cks-502

if ! kubectl get crd constrainttemplates.templates.gatekeeper.sh >/dev/null 2>&1; then
  echo "Thiếu Gatekeeper. Cài: kubectl apply -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/v3.17.1/deploy/gatekeeper.yaml"
  exit 3
fi
if ! kubectl get constrainttemplate k8sallowedrepos >/dev/null 2>&1 || ! kubectl get crd k8sallowedrepos.constraints.gatekeeper.sh >/dev/null 2>&1; then
  echo "Thiếu ConstraintTemplate k8sallowedrepos. Cài: kubectl apply -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper-library/master/library/general/allowedrepos/template.yaml"
  exit 3
fi

kubectl delete k8sallowedrepos ns-allowed-repos --ignore-not-found >/dev/null 2>&1
kubectl delete namespace "$NS" --ignore-not-found --wait=true >/dev/null 2>&1
kubectl create namespace "$NS" >/dev/null
kubectl run legacy -n "$NS" --image=busybox:1.36 --restart=Never -- sleep 3600 >/dev/null
echo "[OK] Setup xong: namespace $NS, pod legacy (busybox:1.36)."
