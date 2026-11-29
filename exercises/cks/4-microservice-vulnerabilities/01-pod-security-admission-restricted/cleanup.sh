#!/usr/bin/env bash
set -u
kubectl delete ns cks-401 --ignore-not-found --wait=false
echo "Đã xoá namespace cks-401."
