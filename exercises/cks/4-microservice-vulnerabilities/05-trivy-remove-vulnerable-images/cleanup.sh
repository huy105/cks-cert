#!/usr/bin/env bash
set -u
kubectl delete ns cks-405 --ignore-not-found --wait=false
rm -rf /tmp/cks-405
echo "Đã dọn bài 4-05."
