#!/usr/bin/env bash
set -u
kubectl delete namespace cks-103 --ignore-not-found --wait=false
echo "Cleanup xong."
