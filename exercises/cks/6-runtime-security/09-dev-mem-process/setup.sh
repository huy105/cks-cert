#!/usr/bin/env bash
# Bài 6-09 setup: 3 deployment giống nhau, 1 cái liên tục mở /dev/mem (chỉ mở đọc, không đọc dữ liệu)
set -u
NS=cks-609

if ! command -v falco >/dev/null 2>&1; then
  echo "[MISSING] Cần Falco trên node này. Cài: https://falco.org/docs/setup/packages/ (apt: thêm repo falcosecurity, 'apt-get install -y falco', chọn driver modern_ebpf)"
  exit 3
fi
command -v kubectl >/dev/null 2>&1 || { echo "[MISSING] kubectl"; exit 3; }

mkdir -p /root/cks-609 /root/cks-backup/609
rm -f /root/cks-609/alert.log
for f in falco.yaml falco_rules.local.yaml; do
  [ -f /etc/falco/$f ] && [ ! -e /root/cks-backup/609/$f ] && cp -p /etc/falco/$f /root/cks-backup/609/$f
done

kubectl create ns $NS --dry-run=client -o yaml | kubectl apply -f - >/dev/null || { echo "[ERROR] Không tạo được namespace $NS, chạy lại setup"; exit 1; }
kubectl -n $NS delete deploy cpu gpu nvidia --ignore-not-found --wait=true >/dev/null 2>&1

apps=(cpu gpu nvidia)
BAD=${apps[$((RANDOM % 3))]}
echo "$BAD" > /root/cks-backup/609/bad

for a in "${apps[@]}"; do
  case $a in cpu) dev=/dev/zero;; gpu) dev=/dev/null;; nvidia) dev=/dev/full;; esac
  [ "$a" = "$BAD" ] && dev=/dev/mem
  # ': < file' chỉ open() read-only rồi đóng, không đọc byte nào
  B64=$(printf 'while true; do (: < %s) 2>/dev/null; sleep 5; done\n' "$dev" | base64 -w0)
  cat <<YAML | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata: {name: $a, namespace: $NS}
spec:
  replicas: 1
  selector: {matchLabels: {app: $a}}
  template:
    metadata: {labels: {app: $a}}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
      - name: $a-worker
        image: busybox:1.36
        command: ["sh", "-c", "echo $B64 | base64 -d | sh"]
        securityContext:
          privileged: true
YAML
done
for a in "${apps[@]}"; do kubectl -n $NS rollout status deploy/$a --timeout=120s >/dev/null || { echo "[ERROR] Deployment chưa Ready, chạy lại setup"; exit 1; }; done

echo "[OK] Đã tạo 3 deployment trong $NS."
