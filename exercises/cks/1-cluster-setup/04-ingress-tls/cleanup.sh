#!/usr/bin/env bash
set -u
kubectl delete namespace cks-104 --ignore-not-found --wait=false
rm -rf /tmp/cks-104
echo "Cleanup xong."
