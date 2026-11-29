#!/usr/bin/env bash
# Bài 6-05 cleanup
set -u
kubectl delete ns cks-605 --ignore-not-found --wait=false >/dev/null 2>&1
rm -rf /root/cks-605 /root/cks-backup/605-bad-pod
echo "[OK] Đã dọn bài 6-05."
