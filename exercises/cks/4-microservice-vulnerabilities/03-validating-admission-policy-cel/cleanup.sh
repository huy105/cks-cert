#!/usr/bin/env bash
set -u
kubectl delete validatingadmissionpolicybinding cks403-deploy-guard-binding --ignore-not-found 2>/dev/null
kubectl delete validatingadmissionpolicy cks403-deploy-guard --ignore-not-found 2>/dev/null
kubectl delete ns cks-403 cks-403-other --ignore-not-found --wait=false
echo "Đã dọn bài 4-03."
