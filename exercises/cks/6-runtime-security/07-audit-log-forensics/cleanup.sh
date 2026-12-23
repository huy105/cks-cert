#!/usr/bin/env bash
# Bài 6-07 cleanup
set -u
kubectl delete ns cks-607 --ignore-not-found --wait=false >/dev/null 2>&1
rm -rf /root/cks-607
echo "[OK] Đã dọn bài 6-07."
