#!/usr/bin/env bash
# Cleanup bài 2-01
set -u
kubectl delete namespace cks-201 --ignore-not-found --wait=false
echo "Đã xoá namespace cks-201."
