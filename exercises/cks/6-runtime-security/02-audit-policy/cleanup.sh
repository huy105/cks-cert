#!/usr/bin/env bash
# Bài 6-02 cleanup: restore apiserver manifest, xoá namespace, policy, log
set -u
M=/etc/kubernetes/manifests/kube-apiserver.yaml
BK=/root/cks-backup/kube-apiserver.yaml.602

wait_api(){ for i in $(seq 1 60); do kubectl get --raw /readyz --request-timeout=5s >/dev/null 2>&1 && return 0; sleep 5; done; return 1; }

if [ -f "$BK" ] && [ -f "$M" ]; then
  if ! cmp -s "$BK" "$M"; then
    cp "$BK" "$M"
    echo "[..] Đã restore $M, đợi apiserver khởi động lại..."
    sleep 15
    wait_api || echo "[WARN] apiserver chưa Ready sau 5 phút, kiểm tra thủ công."
  fi
  rm -f "$BK"
fi

kubectl delete ns cks-602 --ignore-not-found --wait=false >/dev/null 2>&1
rm -rf /etc/kubernetes/audit /var/log/kubernetes/audit
echo "[OK] Đã dọn bài 6-02."
