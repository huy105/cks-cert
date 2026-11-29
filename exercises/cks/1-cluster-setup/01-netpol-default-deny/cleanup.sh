#!/usr/bin/env bash
set -u
kubectl delete namespace cks-101 --ignore-not-found --wait=false
echo "Cleanup xong."
