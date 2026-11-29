#!/usr/bin/env bash
set -u
kubectl delete ns cks-404 --ignore-not-found --wait=false
rm -rf /tmp/cks-404
echo "Đã dọn bài 4-04."
