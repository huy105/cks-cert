#!/usr/bin/env bash
# Bài 6-04 cleanup
set -u
kubectl delete ns cks-604 --ignore-not-found --wait=false >/dev/null 2>&1
kubectl delete runtimeclass gvisor --ignore-not-found >/dev/null 2>&1
echo "[OK] Đã dọn bài 6-04."
