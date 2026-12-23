#!/usr/bin/env bash
set -u
kubectl delete ns cks-409 --ignore-not-found --wait=false
rm -rf /tmp/cks-409
echo "Đã dọn bài 4-09."
