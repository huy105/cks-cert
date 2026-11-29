#!/usr/bin/env bash
# Cleanup bài 2-03: restore manifest kube-apiserver từ backup
set -u
MANIFEST=/etc/kubernetes/manifests/kube-apiserver.yaml
BACKUP=/root/cks-backup/kube-apiserver.yaml.cks-203

if [ -f "$BACKUP" ] && [ "$(id -u)" -eq 0 ]; then
  if ! cmp -s "$BACKUP" "$MANIFEST"; then
    cp -p "$BACKUP" "$MANIFEST"
    echo "Đã restore $MANIFEST từ backup, đợi apiserver lên lại..."
    sleep 10
    for i in $(seq 1 36); do
      kubectl get --raw /readyz >/dev/null 2>&1 && break
      sleep 5
    done
  fi
  kubectl get --raw /readyz >/dev/null 2>&1 && echo "apiserver OK." || echo "[WARN] apiserver chưa sẵn sàng, kiểm tra crictl ps."
  rm -f "$BACKUP"
else
  echo "[SKIP] Không có backup hoặc không phải root - không restore manifest."
fi

kubectl delete namespace cks-203 --ignore-not-found --wait=false 2>/dev/null
echo "Cleanup xong."
