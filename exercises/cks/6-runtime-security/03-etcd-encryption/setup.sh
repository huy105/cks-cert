#!/usr/bin/env bash
# Bài 6-03 setup: backup manifest, tạo secret plaintext trước khi bật encryption
set -u
NS=cks-603
M=/etc/kubernetes/manifests/kube-apiserver.yaml
BK=/root/cks-backup/kube-apiserver.yaml.603

if [ ! -f "$M" ]; then
  echo "[SKIP] Không thấy $M, hãy chạy trên control-plane kubeadm."
  exit 0
fi
command -v kubectl >/dev/null 2>&1 || { echo "[MISSING] kubectl"; exit 3; }
if ! command -v etcdctl >/dev/null 2>&1; then
  echo "[MISSING] Thiếu etcdctl. Cài: 'apt-get install -y etcd-client' hoặc tải từ https://github.com/etcd-io/etcd/releases rồi copy etcdctl vào /usr/local/bin"
  exit 3
fi
if grep -q -- '--encryption-provider-config' "$M"; then
  echo "[SKIP] apiserver đã bật encryption-provider-config; chạy cleanup.sh trước rồi setup lại."
  exit 0
fi

mkdir -p /root/cks-backup /root/cks-603
[ -f "$BK" ] || cp "$M" "$BK"
rm -f /root/cks-603/etcd-evidence.txt

kubectl create ns $NS --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl -n $NS create secret generic db-pass --from-literal=password=plaintext-pass-123 --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl -n $NS create secret generic api-key --from-literal=key=plaintext-key-456 --dry-run=client -o yaml | kubectl apply -f - >/dev/null

echo "[OK] Đã backup manifest vào $BK; tạo secret db-pass, api-key (plaintext trong etcd) ở namespace $NS."
