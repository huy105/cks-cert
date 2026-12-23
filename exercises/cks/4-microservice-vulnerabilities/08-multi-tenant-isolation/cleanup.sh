#!/usr/bin/env bash
set -u
kubectl delete ns cks-408-a cks-408-b cks-408-shared --ignore-not-found --wait=false
echo "Đã dọn bài 4-08."
