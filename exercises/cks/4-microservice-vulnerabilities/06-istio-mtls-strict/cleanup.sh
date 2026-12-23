#!/usr/bin/env bash
set -u
kubectl delete ns cks-406 cks-406-out --ignore-not-found --wait=false
echo "Đã dọn bài 4-06."
