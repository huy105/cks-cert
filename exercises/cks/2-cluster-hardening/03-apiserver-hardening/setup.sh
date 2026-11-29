#!/usr/bin/env bash
# Setup bài 2-03: backup manifest kube-apiserver (không sửa gì)
set -u
MANIFEST=/etc/kubernetes/manifests/kube-apiserver.yaml
BACKUP_DIR=/root/cks-backup
BACKUP="$BACKUP_DIR/kube-apiserver.yaml.cks-203"

if [ ! -f "$MANIFEST" ]; then
  echo "[SKIP] Không thấy $MANIFEST - hãy chạy trên node control-plane kubeadm."
  exit 0
fi
if [ "$(id -u)" -ne 0 ]; then
  echo "[SKIP] Cần quyền root để đọc/sửa $MANIFEST."
  exit 0
fi

mkdir -p "$BACKUP_DIR"
# idempotent: không ghi đè backup gốc nếu đã có
[ -f "$BACKUP" ] || cp -p "$MANIFEST" "$BACKUP"

kubectl create namespace cks-203 --dry-run=client -o yaml | kubectl apply -f - >/dev/null
echo "Setup xong: đã backup manifest vào $BACKUP. Hãy sửa $MANIFEST theo đề."
