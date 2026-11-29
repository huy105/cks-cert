#!/usr/bin/env bash
# Cleanup bài 1-05: khôi phục kubelet config gốc
set -u
CFG=/var/lib/kubelet/config.yaml
BK=/root/cks-backup/kubelet-config.yaml

if [ -f "$BK" ] && [ "$(id -u)" -eq 0 ]; then
  cp -p "$BK" "$CFG"
  systemctl restart kubelet
  for i in $(seq 1 30); do
    systemctl is-active --quiet kubelet && break
    sleep 2
  done
  rm -f "$BK"
  echo "Đã khôi phục kubelet config từ backup."
else
  echo "[SKIP] Không có backup hoặc không phải root - không có gì để khôi phục."
fi
echo "Cleanup xong."
