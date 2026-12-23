#!/usr/bin/env bash
# Bài 6-06 setup: 2 pod sinh sự kiện (spawn shell, chạy package manager)
set -u
NS=cks-606

if ! command -v falco >/dev/null 2>&1; then
  echo "[MISSING] Cần Falco trên node này. Cài: https://falco.org/docs/setup/packages/ (apt: thêm repo falcosecurity, 'apt-get install -y falco', chọn driver modern_ebpf)"
  exit 3
fi
command -v kubectl >/dev/null 2>&1 || { echo "[MISSING] kubectl"; exit 3; }

mkdir -p /root/cks-606 /root/cks-backup/606
rm -f /root/cks-606/events.log
# backup config Falco (chỉ lần đầu)
for f in falco.yaml falco_rules.local.yaml; do
  [ -f /etc/falco/$f ] && [ ! -e /root/cks-backup/606/$f ] && cp -p /etc/falco/$f /root/cks-backup/606/$f
done

kubectl create ns $NS --dry-run=client -o yaml | kubectl apply -f - >/dev/null || { echo "[ERROR] Không tạo được namespace $NS, chạy lại setup"; exit 1; }
kubectl -n $NS delete pod cron-job updater --ignore-not-found --wait=true >/dev/null 2>&1

cat <<YAML | kubectl apply -f - >/dev/null
apiVersion: v1
kind: Pod
metadata: {name: cron-job, namespace: $NS}
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: runner
    image: busybox:1.36
    command: ["sh", "-c", "while true; do sh -c 'echo tick' >/dev/null; sleep 5; done"]
---
apiVersion: v1
kind: Pod
metadata: {name: updater, namespace: $NS}
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: agent
    image: nginx:1.25-alpine
    command: ["sh", "-c", "while true; do apk --version >/dev/null; sleep 7; done"]
YAML
kubectl -n $NS wait --for=condition=Ready pod/cron-job pod/updater --timeout=120s >/dev/null || { echo "[ERROR] Pod chưa Ready, chạy lại setup"; exit 1; }

echo "[OK] Đã tạo 2 pod trong namespace $NS. Thư mục làm bài: /root/cks-606/"
