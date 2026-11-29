#!/usr/bin/env bash
# Cleanup bài 2-02
set -u
kubectl delete clusterrolebinding cks202-app-admin --ignore-not-found
kubectl delete namespace cks-202 --ignore-not-found --wait=false
echo "Đã xoá namespace cks-202 và ClusterRoleBinding cks202-app-admin."
