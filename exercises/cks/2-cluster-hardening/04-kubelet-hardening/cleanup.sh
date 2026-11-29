#!/usr/bin/env bash
# Cleanup bài 2-04: restore kubelet config từ backup
set -u
CFG=/var/lib/kubelet/config.yaml
BACKUP=/root/cks-backup/kubelet-config.yaml.cks-204

if [ -f "$BACKUP" ] && [ "$(id -u)" -eq 0 ]; then
  cp -p "$BACKUP" "$CFG"
  systemctl daemon-reload
  systemctl restart kubelet
  for i in $(seq 1 30); do
    systemctl is-active --quiet kubelet && kubectl get nodes >/dev/null 2>&1 && break
    sleep 3
  done
  rm -f "$BACKUP"
  echo "Đã restore kubelet config và restart kubelet."
else
  echo "[SKIP] Không có backup hoặc không phải root - không restore kubelet config."
fi
