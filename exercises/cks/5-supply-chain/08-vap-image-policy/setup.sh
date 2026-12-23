#!/usr/bin/env bash
set -u
NS=cks-508
kubectl delete validatingadmissionpolicybinding cks-508-image-policy-binding --ignore-not-found >/dev/null 2>&1
kubectl delete validatingadmissionpolicy cks-508-image-policy --ignore-not-found >/dev/null 2>&1
kubectl delete namespace "$NS" --ignore-not-found --wait=true >/dev/null 2>&1
kubectl create namespace "$NS" >/dev/null || { echo "[ERR] không tạo được namespace $NS (cluster/webhook chưa sẵn sàng?), chạy lại setup"; exit 1; }
for _ in $(seq 1 20); do kubectl get sa default -n "$NS" >/dev/null 2>&1 && break; sleep 1; done
kubectl run existing -n "$NS" --image=docker.io/library/nginx:1.25-alpine >/dev/null
echo "[OK] Setup xong: namespace $NS (pod 'existing'). Chưa có policy nào."
