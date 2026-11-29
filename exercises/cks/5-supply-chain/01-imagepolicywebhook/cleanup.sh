#!/usr/bin/env bash
# Cleanup bài 5-01: restore apiserver manifest từ backup, xoá file admission, xoá namespace.
set -u
NS=cks-501
MANIFEST=/etc/kubernetes/manifests/kube-apiserver.yaml
BK=/root/cks-backup/kube-apiserver.yaml.5-01

if [ -f "$MANIFEST" ] && [ -f "$BK" ]; then
  cp -a "$BK" "$MANIFEST"
  echo "[INFO] Đã restore apiserver manifest từ backup. Đợi apiserver lên lại..."
  sleep 5
  for _ in $(seq 1 60); do
    kubectl get --raw /readyz >/dev/null 2>&1 && break
    sleep 5
  done
  rm -f "$BK"
elif [ -f "$MANIFEST" ]; then
  echo "[WARN] Không có backup $BK; không đụng vào apiserver manifest."
fi

kubectl delete namespace "$NS" --ignore-not-found --wait=false 2>/dev/null
[ -d /etc/kubernetes/admission ] && rm -f /etc/kubernetes/admission/admission-config.yaml /etc/kubernetes/admission/kubeconfig-for-webhook.yaml 2>/dev/null
rmdir /etc/kubernetes/admission 2>/dev/null
echo "[OK] Cleanup xong."
