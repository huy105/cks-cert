#!/usr/bin/env bash
# Bài 6-08 cleanup
set -u
kubectl delete ns cks-608 --ignore-not-found --wait=false >/dev/null 2>&1
echo "[OK] Đã dọn bài 6-08."
