#!/usr/bin/env bash
set -u
kubectl delete namespace cks-102 cks-102-prod cks-102-dev --ignore-not-found --wait=false
echo "Cleanup xong."
