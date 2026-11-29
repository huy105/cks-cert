#!/usr/bin/env bash
set -u
if kubectl get crd constrainttemplates.templates.gatekeeper.sh >/dev/null 2>&1; then
  kubectl delete k8sallowedrepos cks402-allowed-repos --ignore-not-found >/dev/null 2>&1
  kubectl delete constrainttemplate k8sallowedrepos --ignore-not-found
fi
kubectl delete ns cks-402 cks-402-other --ignore-not-found --wait=false
rm -rf /tmp/cks-402
echo "Đã dọn bài 4-02."
