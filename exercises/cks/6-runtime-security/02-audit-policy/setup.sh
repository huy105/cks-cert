#!/usr/bin/env bash
# Bài 6-02 setup: backup apiserver manifest, tạo namespace
set -u
NS=cks-602
M=/etc/kubernetes/manifests/kube-apiserver.yaml
BK=/root/cks-backup/kube-apiserver.yaml.602

if [ ! -f "$M" ]; then
  echo "[SKIP] Không thấy $M, hãy chạy trên control-plane kubeadm."
  exit 0
fi
command -v kubectl >/dev/null 2>&1 || { echo "[MISSING] kubectl"; exit 3; }

mkdir -p /root/cks-backup
[ -f "$BK" ] || cp "$M" "$BK"

kubectl create ns $NS --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl -n $NS create configmap app-config --from-literal=mode=prod --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl -n $NS create secret generic db-creds --from-literal=password=s3cr3t --dry-run=client -o yaml | kubectl apply -f - >/dev/null

echo "[OK] Đã backup $M vào $BK và tạo namespace $NS."
