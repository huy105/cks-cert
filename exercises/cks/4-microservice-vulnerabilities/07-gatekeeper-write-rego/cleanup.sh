#!/usr/bin/env bash
set -u
if kubectl get crd constrainttemplates.templates.gatekeeper.sh >/dev/null 2>&1; then
  kubectl delete k8sblockprivileged cks407-block-privileged --ignore-not-found >/dev/null 2>&1
  kubectl delete k8srequiredlabels cks407-require-team --ignore-not-found >/dev/null 2>&1
  kubectl delete constrainttemplate k8sblockprivileged k8srequiredlabels --ignore-not-found
fi
kubectl delete ns cks-407 cks-407-other --ignore-not-found --wait=false
rm -rf /tmp/cks-407
echo "Đã dọn bài 4-07."
